`timescale 1ns / 1ps
`default_nettype none

// karabas: the NVRAM of the RTC of the X16 (MCP7940N SRAM: the KERNAL settings, rtc_x16 mem[0..88] =
// registers $07..$5F) kept in a file: kg_bk_ram (modules) with one sector, kind 0: the firmware
// opens or creates <save dir>/<save name>.sav (core.json loader save_name "x16": /x16/saves/x16.sav),
// it is read into the RTC before the CPU starts (busy: keep the machine in reset), the writes of the
// KERNAL are written back a second after the last one. File byte n = mem[n], bytes 89..511 = 0.
//
// Clocks: kg_bk_ram and the mounter of kg_mcu2 in clk_bus; rtc_x16 in clk (clk_sys, 2 x clk_bus,
// the same PLL). A shadow copy of mem[] in clk_bus serves the saves; the writes of the I2C side
// (nv_snoop_*) come to it by a toggle (they are microseconds apart), the bytes of the restore go to
// rtc_x16 (nv_we) by a toggle and its answer (mem_ack after it).

module x16_nvram #(
    parameter [2:0] SLOT = 3'd3,
    parameter CLK_HZ = 48000000         // clk_bus
) (
    input  wire        clk,             // clk_sys (rtc_x16)
    input  wire        clk_bus,
    input  wire        reset,           // clk_bus: no file (and no writes saved) until start
    input  wire        start,           // clk_bus, one clock: ask for the file (after the ROM is in)
    output wire        busy,            // clk_bus
    output wire        mounted,

    // rtc_x16 (clk)
    output reg         nv_we = 1'b0,
    output reg   [6:0] nv_addr = 7'd0,
    output reg   [7:0] nv_wdata = 8'd0,
    input  wire        nv_snoop_we,
    input  wire  [6:0] nv_snoop_addr,
    input  wire  [7:0] nv_snoop_data,

    // the mounter of kg_mcu2 (clk_bus)
    input  wire  [7:0] sdc_img_mounted,
    input  wire [63:0] sdc_img_size,
    output wire  [7:0] sdc_rd,
    output wire  [7:0] sdc_wr,
    output wire [31:0] sdc_sector,
    input  wire        sdc_busy,
    input  wire        sdc_done,
    input  wire        sdc_error,
    input  wire  [2:0] sdc_slot,
    input  wire        sdc_byte_in_strobe,
    input  wire  [8:0] sdc_byte_addr,
    input  wire  [7:0] sdc_byte_in_data,
    output reg   [7:0] sdc_byte_out_data = 8'd0,    // latency 3 (kg_bk_ram 2 + this register)
    input  wire  [7:0] img_flush,
    output wire        bk_mount,
    output wire        bk_flushed,
    output wire [31:0] bk_size,
    output wire  [7:0] bk_kind,
    output wire  [7:0] bk_result
);

localparam [6:0] NV_BYTES = 7'd89;

// ---------------------------------------------------------------- the I2C writes -> clk_bus
reg        sn_t = 1'b0;
reg  [6:0] sn_a = 7'd0;
reg  [7:0] sn_d = 8'd0;
always @(posedge clk)
    if (nv_snoop_we) begin
        sn_t <= ~sn_t; sn_a <= nv_snoop_addr; sn_d <= nv_snoop_data;
    end
reg [2:0] sn_s = 3'd0;
always @(posedge clk_bus) sn_s <= {sn_s[1:0], sn_t};
wire sn_wr = sn_s[2] ^ sn_s[1];      // sn_a / sn_d stable for a clk_bus clock or more by then

// ---------------------------------------------------------------- kg_bk_ram
wire mem_req, mem_we;
wire [14:0] mem_addr;
wire [7:0] mem_din;
reg  mem_ack = 1'b0;
reg  [7:0] shadow [0:127];
integer i;
initial for (i = 0; i < 128; i = i + 1) shadow[i] = 8'd0;
// the read is registered (a read takes two clocks before mem_ack): no wide async mux
reg  [7:0] sh_q = 8'd0;
reg        sh_in = 1'b0;
always @(posedge clk_bus) begin
    sh_q <= shadow[mem_addr[6:0]];
    sh_in <= mem_addr[14:7] == 8'd0 && mem_addr[6:0] < NV_BYTES;
end
wire [7:0] mem_dout = sh_in ? sh_q : 8'd0;
reg rd_wait = 1'b0;
wire [7:0] bk_out;

kg_bk_ram #(.SLOT(SLOT), .IDLE_CLOCKS(CLK_HZ), .MAX_CLOCKS(CLK_HZ * 2), .MOUNT_CLOCKS(CLK_HZ),
    .GRACE_CLOCKS(CLK_HZ / 100), .TIMEOUT(CLK_HZ / 5), .LINK(2), .SBITS(6)) bk (
    .clk(clk_bus), .reset(reset),
    .start(start), .size(7'd1), .kind(8'h00), .busy(busy), .mounted(mounted), .saving(), .save_error(),
    .wr(sn_wr), .wr_addr({8'd0, sn_a}),
    .mem_req(mem_req), .mem_we(mem_we), .mem_addr(mem_addr), .mem_din(mem_din), .mem_ack(mem_ack),
    .mem_dout(mem_dout),
    .img_mounted(8'd0), .img_size(64'd0), .img_data_wr(1'b0), .img_data_addr(9'd0), .img_data(8'd0),
    .img_result_wr(1'b0), .img_result(8'd0), .img_sum(16'd0), .img_flush(img_flush), .img_q_wr(), .img_q_di(),
    .img_q_ack(1'b0),
    .sdc_img_mounted_i(sdc_img_mounted), .sdc_img_size_i(sdc_img_size), .sdc_rd_o(sdc_rd), .sdc_wr_o(sdc_wr),
    .sdc_sector_o(sdc_sector), .sdc_busy_i(sdc_busy), .sdc_done_i(sdc_done), .sdc_error_i(sdc_error),
    .sdc_slot_i(sdc_slot), .sdc_byte_in_strobe_i(sdc_byte_in_strobe), .sdc_byte_addr_i(sdc_byte_addr),
    .sdc_byte_in_data_i(sdc_byte_in_data), .sdc_byte_out_data_o(bk_out),
    .bk_mount(bk_mount), .bk_flushed(bk_flushed), .bk_size(bk_size), .bk_kind(bk_kind), .bk_result(bk_result)
);
always @(posedge clk_bus) sdc_byte_out_data <= bk_out;

// ---------------------------------------------------------------- the memory port (clk_bus)
// reads: the shadow (two clocks); writes (the restore): the shadow and rtc_x16 (bytes 0..88), ack after
// clk took it
reg        rs_t = 1'b0, rs_wait = 1'b0;
reg  [6:0] rs_a = 7'd0;
reg  [7:0] rs_d = 8'd0;
reg  [2:0] ra_s = 3'd0;
reg        ra_t = 1'b0;               // clk: the answer
reg        nz = 1'b0;                 // the file has a non-zero byte before $5F
// a file of zeros (new) restores $5F = $FF: the settings checksum fails, the KERNAL takes its
// defaults (as the power-on contents of rtc_x16)
wire [7:0] rs_din = (mem_addr[6:0] == NV_BYTES - 7'd1 && !nz && mem_din == 8'd0) ? 8'hFF : mem_din;
wire rs_take = mem_req && !mem_ack && mem_we && mem_addr[14:7] == 8'd0 && mem_addr[6:0] < NV_BYTES &&
               !rs_wait && !sn_wr;        // one write port of the shadow: the I2C write first
always @(posedge clk_bus) begin
    if (sn_wr) shadow[sn_a] <= sn_d;
    else if (rs_take) shadow[mem_addr[6:0]] <= rs_din;
end
always @(posedge clk_bus) begin
    ra_s <= {ra_s[1:0], ra_t};
    mem_ack <= 1'b0;
    if (reset) begin rs_wait <= 1'b0; rd_wait <= 1'b0; end
    else if (mem_req && !mem_ack) begin
        if (!mem_we) begin
            rd_wait <= !rd_wait;
            if (rd_wait) mem_ack <= 1'b1;
        end
        else if (mem_addr[14:7] != 8'd0 || mem_addr[6:0] >= NV_BYTES) mem_ack <= 1'b1;
        else if (rs_take) begin
            rs_wait <= 1'b1; rs_t <= ~rs_t; rs_a <= mem_addr[6:0]; rs_d <= rs_din;
            nz <= (mem_addr[6:0] == 7'd0) ? (mem_din != 8'd0) : (nz | (mem_din != 8'd0));
        end else if (rs_wait && (ra_s[2] ^ ra_s[1])) begin
            rs_wait <= 1'b0; mem_ack <= 1'b1;
        end
    end
end

// ---------------------------------------------------------------- the restore writes (clk)
reg [2:0] rs_s = 3'd0;
reg       rs_pend = 1'b0;
always @(posedge clk) begin
    rs_s <= {rs_s[1:0], rs_t};
    nv_we <= 1'b0;
    if (rs_s[2] ^ rs_s[1]) rs_pend <= 1'b1;
    // the I2C side wins a clock where it writes (rtc_x16: one write port): try again after it
    if (rs_pend && !nv_we && !nv_snoop_we) begin
        nv_we <= 1'b1; nv_addr <= rs_a; nv_wdata <= rs_d;
    end
    if (nv_we && !nv_snoop_we) begin
        rs_pend <= 1'b0; ra_t <= ~ra_t;
    end
end

endmodule

`default_nettype wire
