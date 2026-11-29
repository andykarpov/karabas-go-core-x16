`timescale 1ns / 1ps
`default_nettype none

// karabas: the VRAM of VERA (main_ram, 32K x 32) on the board SRAM (2 x 2M x 8, 10 ns: one 16-bit
// word MD[15:0] at the word address MA[20:0], byte writes by MWR_N[1:0]).
//
// clk100 = 4 x clk25, from the same PLL, rising edges aligned. VERA forms a request (vram_if
// ram_addr / ram_wrdata / ram_wrnibblesel / ram_write / ram_req, combinational) during a clk25 cycle
// j; the SPRAM of the original latches it at the edge j+1 and gives the read data during cycle j+1.
// Here the request is taken 20 ns into cycle j (sub-clock 2, the request is stable by then: a
// multicycle path of 2 clk100 periods), and the window of 4 clk100 periods from there does it:
//   read:  E0 low word address, E2 low word in + high word address, E0' high word in = rddata
//          (valid 20 ns after the edge j+1, 20 ns before the edge j+2 that uses it)
//   write: whole bytes only, E0 the low word (address, data, WE pulse E0+5..E1+5 by an ODDR2 of
//          the board top), E2 the high word; a word without selected bytes is skipped
// A write with a part of a byte (FX 4-bit mode, cache write with a nibble mask) cannot read and
// write in one window (registered pads): its window reads the words, the merged words stay
// pending and are written in the first window without a request after the data came; meanwhile
// ram_busy (clk25) holds the grants of the layer / sprite ports, the CPU port (if0) still runs and
// its reads see the pending bytes.
//
// The pads: sram_a, sram_dq_o / sram_dq_oe, sram_oe_n are registered here (pack them into the
// IOBs); sram_we_slot[1:0] = 1 asks the top for a WE pulse of that byte lane in this slot pair: the top
// makes it with an ODDR2 (DDR_ALIGNMENT C0) on clk100, D0 = ~sram_we_slot, D1 = ~sram_we_next: WE low
// from the middle of the first clock of the pair to the middle of the second (10 ns, ending 5 ns
// before the address changes);
// sram_dq_i is the pad: it is registered here in sram_cap (pack it into the IOBs) at E2 and E0'
// only (clock enable), so sram_cap holds each word for 2 clk100 periods.

module x16_vram_sram (
    input  wire        clk100,
    input  wire        clk25,
    input  wire        reset,

    // VERA (clk25 domain, combinational from its registers)
    input  wire [14:0] v_addr,
    input  wire [31:0] v_wrdata,
    input  wire  [7:0] v_mask,
    input  wire        v_write,
    input  wire        v_req,
    output wire [31:0] v_rddata,             // valid from just after E0' to E2' (the edge j+2)
    output reg         v_busy = 1'b0,        // clk25

    // the SRAM pads
    output reg  [20:0] sram_a = 21'd0,
    output reg  [15:0] sram_dq_o = 16'd0,
    output reg         sram_dq_oe = 1'b0,
    output reg         sram_oe_n = 1'b1,
    output reg   [1:0] sram_we_slot = 2'b00,
    output wire  [1:0] sram_we_next,          // what sram_we_slot gets at the next edge (the WE ODDR2)
    input  wire [15:0] sram_dq_i
);

// ------------------------------------------------------------- the phase of clk25 in clk100
reg tg = 1'b0;
always @(posedge clk25) tg <= ~tg;
reg tg_s = 1'b0, tg_s2 = 1'b0;
always @(posedge clk100) begin
    tg_s  <= tg;
    tg_s2 <= tg_s;
end
wire start = tg_s ^ tg_s2;      // true in the clk100 cycle that ends at sub-clock 2 of a clk25 cycle
reg [1:0] slot = 2'd0;          // 0 after E0, 1 after E1, 2 after E2, 3 after E3
always @(posedge clk100) slot <= start ? 2'd0 : slot + 2'd1;

// ------------------------------------------------------------- the request of this window
wire [3:0] full_b, part_b, any_b;
genvar gi;
generate for (gi = 0; gi < 4; gi = gi + 1) begin : bytes
    assign full_b[gi] = v_mask[2*gi] & v_mask[2*gi+1];
    assign any_b[gi]  = v_mask[2*gi] | v_mask[2*gi+1];
    assign part_b[gi] = any_b[gi] & ~full_b[gi];
end endgenerate
wire v_partial = v_write & (|part_b);

// the pending part-byte write: both words merged with byte enables
reg        pend = 1'b0;          // a pending write exists
reg        pend_ready = 1'b0;    // its merged data is complete (the read window ended)
reg [14:0] pend_addr = 15'd0;
reg [31:0] pend_wdata = 32'd0;
reg  [7:0] pend_mask = 8'd0;
reg [31:0] pend_word = 32'd0;    // the merged word
reg  [3:0] pend_be = 4'd0;       // its bytes to write

// window state
reg  [1:0] w_op = 2'd0;          // 0 none, 1 read, 2 write, 3 flush the pending write
reg [14:0] w_addr = 15'd0;
reg [31:0] w_data = 32'd0;
reg  [3:0] w_be = 4'd0;
reg        w_rmw = 1'b0;         // the read of a part-byte write (fills pend_word)
reg [15:0] lo_word = 16'd0;
reg [15:0] sram_cap = 16'd0;     // the pad register (IOB)
reg        r_fwd = 1'b0;         // the read that comes back now is forwarded from the pending write
reg  [3:0] r_be = 4'd0;
reg        r_rmw = 1'b0;         // ... is the read of a part-byte write

function [31:0] merge;           // old word with the selected nibbles of new
    input [31:0] old_w;
    input [31:0] new_w;
    input  [7:0] m;
    integer n;
    begin
        for (n = 0; n < 8; n = n + 1)
            merge[4*n +: 4] = m[n] ? new_w[4*n +: 4] : old_w[4*n +: 4];
    end
endfunction

wire [31:0] rd_now = {sram_cap, lo_word};       // from just after E0' to E2'
assign v_rddata = {r_fwd && r_be[3] ? pend_word[31:24] : rd_now[31:24],
                   r_fwd && r_be[2] ? pend_word[23:16] : rd_now[23:16],
                   r_fwd && r_be[1] ? pend_word[15:8]  : rd_now[15:8],
                   r_fwd && r_be[0] ? pend_word[7:0]   : rd_now[7:0]};


assign sram_we_next = reset ? 2'b00 :
                      start ? ((v_req && v_write && !v_partial) ? full_b[1:0] :
                               (!v_req && pend && pend_ready)   ? pend_be[1:0] : 2'b00) :
                      (slot == 2'd1 && (w_op == 2'd2 || w_op == 2'd3)) ? w_be[3:2] : 2'b00;

always @(posedge clk100) sram_we_slot <= sram_we_next;

always @(posedge clk100) begin
    if (reset) begin
        w_op <= 2'd0; pend <= 1'b0; pend_ready <= 1'b0;
        sram_dq_oe <= 1'b0; sram_oe_n <= 1'b1;
    end else begin
        if (start || slot == 2'd1) sram_cap <= sram_dq_i;       // E0' / E2: the pad register
        if (slot == 2'd2) lo_word <= sram_cap;                   // E3: the low word
        if (slot == 2'd0 && r_rmw) begin                         // E1': the read of a part-byte write is in
            pend_word  <= merge(rd_now, pend_wdata, pend_mask);
            pend_ready <= 1'b1;
        end
        if (start) begin
            // ---- the end of the last window (E0'): what comes back now
            r_rmw <= (w_op == 2'd1) && w_rmw;
            r_fwd <= (w_op == 2'd1) && !w_rmw && pend && pend_ready && (w_addr == pend_addr);
            r_be  <= pend_be;
            // ---- the new window (E0)
            w_rmw <= 1'b0;
            if (v_req && !v_write) begin
                w_op <= 2'd1; w_addr <= v_addr;
            end else if (v_req && v_write && !v_partial) begin
                w_op <= 2'd2; w_addr <= v_addr; w_data <= v_wrdata; w_be <= full_b;
            end else if (v_req && v_partial) begin
                // read the word, keep the write pending (one pending write at a time: the CPU
                // port gives at most one write per CPU access, several clk25 cycles apart)
                w_op <= 2'd1; w_addr <= v_addr; w_rmw <= 1'b1;
                pend <= 1'b1; pend_ready <= 1'b0;
                pend_addr <= v_addr; pend_wdata <= v_wrdata; pend_mask <= v_mask;
                pend_be <= any_b;
            end else if (pend && pend_ready) begin
                w_op <= 2'd3; w_addr <= pend_addr; w_data <= pend_word; w_be <= pend_be;
                pend <= 1'b0; pend_ready <= 1'b0;   // written in this window
            end else
                w_op <= 2'd0;
        end

        // ---- the pads, per slot of the new window
        if (start) begin                                   // E0: the low word
            sram_a <= {6'd0, (v_req ? v_addr : pend_addr), 1'b0};
            if (v_req && v_write && !v_partial) begin
                sram_dq_o <= v_wrdata[15:0]; sram_dq_oe <= 1'b1; sram_oe_n <= 1'b1;   // WE only on the bytes
            end else if (!v_req && pend && pend_ready) begin
                sram_dq_o <= pend_word[15:0]; sram_dq_oe <= 1'b1; sram_oe_n <= 1'b1;
            end else begin
                sram_dq_oe <= 1'b0; sram_oe_n <= 1'b0;   // read (or idle: a harmless read)
            end
        end else if (slot == 2'd1) begin                   // E2: the high word
            sram_a  <= {6'd0, w_addr, 1'b1};
            if (w_op == 2'd2 || w_op == 2'd3) begin
                sram_dq_o <= w_data[31:16]; sram_dq_oe <= 1'b1; sram_oe_n <= 1'b1;
            end else begin
                sram_dq_oe <= 1'b0; sram_oe_n <= 1'b0;
            end
        end
    end
end

// ------------------------------------------------------------- busy (clk25)
// set at the clk25 edge after the window of the part-byte read was opened, kept until the window
// of its flush opened (the layer / sprite ports get no grant in those clk25 cycles: 2 at least)
always @(posedge clk25) v_busy <= pend | (v_req & v_partial);

endmodule

`default_nettype wire
