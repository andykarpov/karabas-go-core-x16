`timescale 1ns / 1ps
`default_nettype none

// karabas: the cartridge of the X16 (ROM banks 32-255, 3.5 MB of the SDRAM at 0x480000) from a file of
// the loader of the firmware (an FL item), as x16emu -cart and cart_backer of vinej's MiSTer core:
//   - at the start of a load (active rises) and on eject the writable mask is cleared (256 clocks) and
//     bytes 0..15 of bank 32 zeroed (the "CX16" boot signature: a cart without bank 32, or none, must
//     not boot the one before it); ready low meanwhile (the firmware asks before each 512-byte packet
//     and gives up after 100 ms: zeroing all 3.5 MB, ~0.46 s, is too slow). The other banks keep what
//     the cart before left there (a typed cart reads its absent banks as that, not as 0);
//   - a typed .crt (makecart: "CX16 CARTRIDGE\r\n" magic, bank_info[224] at bytes 256..479, then a
//     16 KB block for each bank with bank_info odd, in bank order): each block goes to its bank,
//     bank_info > 1 (RAM / NVRAM) makes the bank writable (the RAM stays volatile, as x16emu);
//   - any other file is a raw ROM image: file offset 0 = bank 32 offset 0, read only.
// Bytes 0..15 are written as for a raw image (the magic is not known yet; inside a packet a byte
// comes every 250 ns, no time to hold them): a typed file without a bank 32 block zeroes them again
// while its bank_info comes (bytes 256..479 write nothing).
// The stream: one byte per wr (one clock) with off = the file offset, at most one per 24 clocks;
// the SDRAM port: s_wr one clock with s_addr / s_data, s_busy high from the next clock until the
// write is done (x16_sdram ld_*: one CPU cycle, 12 clocks, with the machine in reset).
// busy is high from the start of a load or an eject until its last write: keep the machine in reset.

module x16_cart_ld #(
    parameter [21:0] CART_BYTES = 22'h380000    // banks 32-255 (a test: fewer)
) (
    input  wire        clk,
    input  wire        active,        // the load of the cart item is running
    input  wire        eject,         // one clock
    input  wire        wr,            // one clock: a byte of the file
    input  wire [22:0] off,
    input  wire  [7:0] data,
    output wire        ready,
    output wire        busy,

    output reg         s_wr = 1'b0,
    output reg  [24:0] s_addr = 25'd0,
    output reg   [7:0] s_data = 8'd0,
    input  wire        s_busy,

    // the writable banks (a 256 x 1 distributed RAM): rd_wr = bank rd_bank takes CPU writes
    input  wire  [7:0] rd_bank,
    output wire        rd_wr
);

function [7:0] magic_byte(input [3:0] i);
    case (i)
        4'd0: magic_byte = "C";  4'd1: magic_byte = "X";  4'd2: magic_byte = "1";  4'd3: magic_byte = "6";
        4'd4: magic_byte = " ";  4'd5: magic_byte = "C";  4'd6: magic_byte = "A";  4'd7: magic_byte = "R";
        4'd8: magic_byte = "T";  4'd9: magic_byte = "R";  4'd10: magic_byte = "I"; 4'd11: magic_byte = "D";
        4'd12: magic_byte = "G"; 4'd13: magic_byte = "E"; 4'd14: magic_byte = 8'h0D; default: magic_byte = 8'h0A;
    endcase
endfunction

reg active_d = 1'b0;
reg wiping = 1'b0;
reg [21:0] wipe_a = 22'd0;    // wiping: the byte; zeroing: bytes 0..15 of bank 32
reg zeroing = 1'b0;
reg magic_ok = 1'b1;
reg typed = 1'b0;
reg [7:0] plist [0:223];      // the banks with a data block, in file order
reg [7:0] pcnt = 8'd0, pidx = 8'd0;
reg [13:0] boff = 14'd0;
reg wm [0:255];               // the writable mask
integer k;
initial for (k = 0; k < 256; k = k + 1) wm[k] = 1'b0;
assign rd_wr = wm[rd_bank];
reg wm_we = 1'b0;
reg [7:0] wm_a = 8'd0;
reg wm_d = 1'b0;
always @(posedge clk) if (wm_we) wm[wm_a] <= wm_d;

reg in_pend = 1'b0;           // a byte to place
reg [22:0] in_off = 23'd0;
reg [7:0] in_data = 8'd0;

assign ready = !wiping && !zeroing && !(active && !active_d);   // low from the start: the first packet waits
assign busy = active || wiping || zeroing || in_pend || s_wr || s_busy;

wire can_wr = !s_wr && !s_busy;

// where the pending byte goes (in_go: it is written)
wire in_hdr = typed && in_off < 23'd480;                            // the header of a typed file
wire in_go = typed ? (!in_hdr && pidx != pcnt) : (in_off < {1'b0, CART_BYTES});
wire [24:0] in_addr = typed ? {3'b001, 8'd32 + plist[pidx], boff} : {3'b001, 22'h080000 + in_off[21:0]};

always @(posedge clk) begin
    active_d <= active;
    s_wr <= 1'b0;
    wm_we <= 1'b0;
    if ((active && !active_d) || eject) begin
        wiping <= 1'b1; wipe_a <= 22'd0; zeroing <= 1'b0;
        in_pend <= 1'b0; magic_ok <= 1'b1; typed <= 1'b0;
        pcnt <= 8'd0; pidx <= 8'd0; boff <= 14'd0;
    end else if (wiping) begin
        // the mask, one bank per clock; then the signature (zeroing)
        wm_we <= 1'b1; wm_a <= wipe_a[7:0]; wm_d <= 1'b0;
        wipe_a <= wipe_a + 22'd1;
        if (wipe_a[7:0] == 8'd255) begin
            wiping <= 1'b0; zeroing <= 1'b1; wipe_a <= 22'd0;
        end
    end else begin
        // a new byte (taken in any state: one comes every 24 clocks or more, a write takes 12)
        if (wr && active) begin
            in_pend <= 1'b1; in_off <= off; in_data <= data;
        end
        if (in_pend) begin
            // the magic, the bank_info table: no write
            if (in_off < 23'd16) begin
                if (in_data != magic_byte(in_off[3:0])) magic_ok <= 1'b0;
                if (in_off == 23'd15) typed <= magic_ok && in_data == magic_byte(4'd15);
            end
            if (in_hdr && in_off >= 23'd256) begin
                if (in_data > 8'd1) begin
                    wm_we <= 1'b1; wm_a <= 8'd32 + in_off[7:0]; wm_d <= 1'b1;
                end
                if (in_data[0]) begin
                    plist[pcnt] <= in_off[7:0];
                    pcnt <= pcnt + 8'd1;
                end
                if (in_off == 23'd256 && !in_data[0]) begin
                    zeroing <= 1'b1; wipe_a <= 22'd0;     // no bank 32 block: drop the magic written there
                end
            end
            if (!in_go)
                in_pend <= wr && active;
            else if (can_wr) begin
                s_wr <= 1'b1; s_addr <= in_addr; s_data <= in_data;
                if (typed) begin
                    boff <= boff + 14'd1;
                    if (boff == 14'h3FFF) pidx <= pidx + 8'd1;
                end
                in_pend <= wr && active;
            end
        end else if (zeroing && can_wr) begin
            s_wr <= 1'b1; s_addr <= {3'b001, 8'd32, 10'd0, wipe_a[3:0]}; s_data <= 8'h00;
            if (wipe_a[3:0] == 4'd15) zeroing <= 1'b0;
            wipe_a <= wipe_a + 22'd1;
        end
    end
end

endmodule

`default_nettype wire
