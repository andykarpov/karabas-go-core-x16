`timescale 1ns / 1ps
`default_nettype none

// karabas: the CPU memory of the X16 in the SDRAM of the board (32 MB, 16 bit: 4 banks x 8192 rows x
// 512 columns), clk 96 MHz = 12 clocks per CPU cycle (x16_machine cpu_phase 0..11), CAS latency 2.
//
// One access per CPU cycle, all in its own window (ACT + READ / WRITE with auto precharge):
//   phase 2: the request of x16_machine (mem_req, mem_addr, mem_we, mem_wdata) -> ACT at its end
//   phase 4: READA / WRITEA (tRCD 2 clocks)
//   phase 8: the read data in (CL 2 + the SDR_CLK phase, see the top), mem_rdata from phase 9
// A window without a CPU request does a load write (ld_*: the ROM / cartridge files of the
// firmware) or an auto refresh (tRFC 7 clocks: done before the next ACT). The refresh is owed
// every 7.8 us; when 2 are owed and the CPU asks, the window refreshes and mem_ready = 0 (the
// machine repeats that cycle).
//
// The byte address: [0] the byte of the word (DQM), [9:1] the column, [22:10] the row, [24:23]
// the bank. Commands and address are registered outputs (pack into the IOBs), the read data is
// registered at the pad (sdr_dq_q).

module x16_sdram (
    input  wire        clk,
    input  wire        init,            // reset: run the init sequence
    input  wire  [3:0] phase,           // cpu_phase of x16_machine

    // the CPU
    input  wire        mem_req,         // one clock in phase 2
    input  wire [24:0] mem_addr,
    input  wire        mem_we,
    input  wire  [7:0] mem_wdata,
    output wire  [7:0] mem_rdata,       // from phase 9 to the end of phase 8 of the next cycle
    output reg         mem_ready = 1'b1,

    // load writes (one byte at a time: ld_wr one clock with ld_addr / ld_data, then ld_busy until done)
    input  wire        ld_wr,
    input  wire [24:0] ld_addr,
    input  wire  [7:0] ld_data,
    output wire        ld_busy,

    // the chip
    output reg  [12:0] sdr_a = 13'd0,
    output reg   [1:0] sdr_ba = 2'd0,
    output reg         sdr_cs_n = 1'b1,
    output reg         sdr_ras_n = 1'b1,
    output reg         sdr_cas_n = 1'b1,
    output reg         sdr_we_n = 1'b1,
    output reg   [1:0] sdr_dqm = 2'b11,
    output reg  [15:0] sdr_dq_o = 16'd0,
    output reg         sdr_dq_oe = 1'b0,
    input  wire [15:0] sdr_dq_i
);

// commands {cs_n, ras_n, cas_n, we_n}
localparam [3:0] C_NOP = 4'b0111, C_ACT = 4'b0011, C_READ = 4'b0101, C_WRITE = 4'b0100,
                 C_PRE = 4'b0010, C_REF = 4'b0001, C_MRS = 4'b0000;
// mode: burst 1, sequential, CL 2, single write
localparam [12:0] MODE = 13'b000_0_00_010_0_000;

reg [3:0] cmd = C_NOP;
always @* {sdr_cs_n, sdr_ras_n, sdr_cas_n, sdr_we_n} = cmd;

// ------------------------------------------------------------------ init
// 125 us of waiting (12000 clocks), then a step every 16 clocks: 0 PRECHARGE ALL, 1..8 AUTO REFRESH,
// 9 LOAD MODE, 10 ready
reg [13:0] icnt = 14'd0;
reg  [3:0] istep = 4'd0;
reg        ready = 1'b0;
wire       istep_go = (icnt == 14'd12000);
always @(posedge clk) begin
    if (init) begin
        icnt <= 14'd0; istep <= 4'd0; ready <= 1'b0;
    end else if (!ready) begin
        if (istep_go) begin
            icnt <= 14'd12000 - 14'd16;
            istep <= istep + 4'd1;
            if (istep == 4'd10) ready <= 1'b1;
        end else
            icnt <= icnt + 14'd1;
    end
end

// ------------------------------------------------------------------ the loads
reg        ld_pend = 1'b0;
reg [24:0] ld_a = 25'd0;
reg  [7:0] ld_d = 8'd0;
assign ld_busy = ld_pend;

// ------------------------------------------------------------------ refresh debt
reg [9:0] rcnt = 10'd0;           // 7.8 us = 748 clocks: owe one
reg [2:0] owed = 3'd0;
wire      ref_now;                // a refresh is done in this window
always @(posedge clk) begin
    if (rcnt == 10'd740) rcnt <= 10'd0; else rcnt <= rcnt + 10'd1;
    case ({rcnt == 10'd740, ref_now})
        2'b10: if (owed != 3'd7) owed <= owed + 3'd1;
        2'b01: if (owed != 3'd0) owed <= owed - 3'd1;
        default: ;
    endcase
end

// ------------------------------------------------------------------ the window
localparam [1:0] W_NONE = 2'd0, W_CPU = 2'd1, W_LD = 2'd2, W_REF = 2'd3;
reg  [1:0] w = W_NONE;
reg        w_we = 1'b0;
reg [24:0] w_a = 25'd0;
reg  [7:0] w_d = 8'd0;
reg [15:0] sdr_dq_q = 16'hFFFF;   // the pad register of the read data
assign mem_rdata = w_a[0] ? sdr_dq_q[15:8] : sdr_dq_q[7:0];

wire start = ready && (phase == 4'd2);
wire take_ref = start && (owed >= 3'd2 || (owed != 3'd0 && !mem_req && !ld_pend));
assign ref_now = take_ref;

always @(posedge clk) begin
    cmd <= C_NOP;
    sdr_dq_oe <= 1'b0;
    if (phase == 4'd8) sdr_dq_q <= sdr_dq_i;           // the pad register (IOB, clock enable)
    if (ld_wr && !ld_pend) begin
        ld_pend <= 1'b1;
        ld_a <= ld_addr;
        ld_d <= ld_data;
    end
    if (!ready) begin
        // the init sequence: PRECHARGE ALL, 8 x AUTO REFRESH (12 clocks apart), MODE
        sdr_dqm <= 2'b11;
        if (istep_go) begin
            if (istep == 4'd0) begin
                cmd <= C_PRE; sdr_a[10] <= 1'b1;
            end else if (istep <= 4'd8)
                cmd <= C_REF;
            else if (istep == 4'd9) begin
                cmd <= C_MRS; sdr_ba <= 2'b00; sdr_a <= MODE;
            end
        end
    end else begin
        if (start) begin
            mem_ready <= 1'b1;
            if (take_ref) begin
                w <= W_REF;
                cmd <= C_REF;
                if (mem_req) mem_ready <= 1'b0;          // the machine repeats this cycle
            end else if (mem_req) begin
                w <= W_CPU; w_we <= mem_we; w_a <= mem_addr; w_d <= mem_wdata;
                cmd <= C_ACT; sdr_ba <= mem_addr[24:23]; sdr_a <= mem_addr[22:10];
            end else if (ld_pend) begin
                w <= W_LD; w_we <= 1'b1; w_a <= ld_a; w_d <= ld_d;
                cmd <= C_ACT; sdr_ba <= ld_a[24:23]; sdr_a <= ld_a[22:10];
            end else
                w <= W_NONE;
        end
        if (phase == 4'd4 && (w == W_CPU || w == W_LD)) begin
            cmd <= w_we ? C_WRITE : C_READ;
            sdr_ba <= w_a[24:23];
            sdr_a <= {2'b00, 1'b1, 1'b0, w_a[9:1]};      // A10: auto precharge
            sdr_dqm <= w_we ? (w_a[0] ? 2'b01 : 2'b10) : 2'b00;
            sdr_dq_o <= {w_d, w_d};
            sdr_dq_oe <= w_we;
            if (w == W_LD) ld_pend <= 1'b0;
        end
    end
end

endmodule

`default_nettype wire
