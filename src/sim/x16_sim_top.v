`timescale 1ns / 1ps
`default_nettype none
// Simulation top: x16_machine + x16_vram_sram + a model of the SRAM (VRAM only: 64K words).
// The CPU memory (mem_*) and everything else are driven by sim_x16.cpp.
module x16_sim_top (
    input  wire        clk_sys,
    input  wire        clk100,
    input  wire        clk25,
    input  wire        reset,
    input  wire        cpu_65c02,
    output wire [24:0] mem_addr,
    output wire        mem_req,
    output wire        mem_we,
    output wire  [7:0] mem_wdata,
    input  wire  [7:0] mem_rdata,
    input  wire        mem_ready,
    output wire  [3:0] vga_r, output wire [3:0] vga_g, output wire [3:0] vga_b,
    output wire        vga_hs, output wire vga_vs, output wire vga_de,
    output wire [15:0] vera_audio_l, output wire [15:0] vera_audio_r,
    output wire [15:0] ym_audio_l, output wire [15:0] ym_audio_r,
    input  wire        sd_img,
    output wire        spi_sck, output wire spi_mosi, input wire spi_miso, output wire spi_cs_n,
    output wire        sdi_cs, output wire sdi_tx_stb, output wire [7:0] sdi_tx_data,
    input  wire  [7:0] sdi_rx_data,
    input  wire [10:0] ps2_key,
    input  wire [24:0] ps2_mouse,
    input  wire [11:0] joy1,
    input  wire [64:0] rtc,
    output wire        uart0_txd, output wire uart1_txd,
    output wire [15:0] cpu_pc,
    output wire        vram_busy_o,
    // debug (sim/sim_x16.cpp --trace-pc)
    output wire [15:0] dbg_a,
    output wire        dbg_rwn,
    output wire  [7:0] dbg_di,
    output wire        dbg_en,
    output wire        dbg_rst_n,
    output wire        dbg_c02,
    // the VRAM for --text: one word
    input  wire [15:0] peek_addr,
    output wire [15:0] peek_data
);
    // the inputs of the harness registered (the model then never evaluates the machine on an input
    // change, only on the clocks)
    reg  [7:0] mem_rdata_q; reg mem_ready_q = 1'b1; reg sd_img_q, spi_miso_q; reg [7:0] sdi_rx_q;
    reg [10:0] ps2_key_q; reg [24:0] ps2_mouse_q; reg [11:0] joy1_q; reg [64:0] rtc_q; reg c02_q;
    always @(posedge clk_sys) begin
        mem_rdata_q <= mem_rdata; mem_ready_q <= mem_ready; sd_img_q <= sd_img; sdi_rx_q <= sdi_rx_data;
        ps2_key_q <= ps2_key; ps2_mouse_q <= ps2_mouse; joy1_q <= joy1; rtc_q <= rtc; c02_q <= cpu_65c02;
    end
    always @(posedge clk25) spi_miso_q <= spi_miso;
    assign dbg_a = m.cpu_a; assign dbg_rwn = m.cpu_rwn; assign dbg_di = m.cpu_di; assign dbg_en = m.cpu_en;
    assign dbg_rst_n = m.cpu_reset_n; assign dbg_c02 = m.cpu02_sel;
    wire [14:0] vram_addr; wire [31:0] vram_wrdata, vram_rddata; wire [7:0] vram_mask;
    wire vram_write, vram_req, vram_busy;
    assign vram_busy_o = vram_busy;

    x16_machine m (
        .clk_sys(clk_sys), .reset(reset), .clk_vera(clk25),
        .cpu_65c02(c02_q), .cart_all_ram(1'b0), .cart_bank(), .cart_bank_wr(1'b0),
        .mem_addr(mem_addr), .mem_req(mem_req), .mem_we(mem_we), .mem_wdata(mem_wdata),
        .mem_rdata(mem_rdata_q), .mem_ready(mem_ready_q),
        .vram_addr(vram_addr), .vram_wrdata(vram_wrdata), .vram_wrnibblesel(vram_mask),
        .vram_write(vram_write), .vram_rddata(vram_rddata), .vram_req(vram_req), .vram_busy(vram_busy),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b), .vga_hs(vga_hs), .vga_vs(vga_vs), .vga_de(vga_de),
        .vera_audio_l(vera_audio_l), .vera_audio_r(vera_audio_r), .ym_audio_l(ym_audio_l), .ym_audio_r(ym_audio_r),
        .sd_img(sd_img_q), .spi_sck(spi_sck), .spi_mosi(spi_mosi), .spi_miso(spi_miso_q), .spi_cs_n(spi_cs_n),
        .sdi_cs(sdi_cs), .sdi_tx_stb(sdi_tx_stb), .sdi_tx_data(sdi_tx_data), .sdi_rx_data(sdi_rx_q),
        .ps2_key(ps2_key_q), .ps2_mouse(ps2_mouse_q), .ps2_wheel(8'd0), .joy1(joy1_q), .joy2(12'd0),
        .rtc(rtc_q), .nv_we(1'b0), .nv_addr(7'd0), .nv_wdata(8'd0),
        .nv_snoop_we(), .nv_snoop_addr(), .nv_snoop_data(), .nv_dirty_toggle(),
        .uart0_rxd(1'b1), .uart0_txd(uart0_txd), .uart0_cts(1'b0), .uart0_rts(),
        .uart1_rxd(1'b1), .uart1_txd(uart1_txd), .uart1_cts(1'b0), .uart1_rts(),
        .act_led(), .cpu_pc(cpu_pc)
    );

    wire [20:0] sram_a; wire [15:0] sram_dq_o; wire sram_dq_oe, sram_oe_n; wire [1:0] sram_we_slot;
    reg  [15:0] sram [0:65535];
    assign peek_data = sram[peek_addr];
    wire [15:0] sram_dq_i = sram_oe_n ? 16'hFFFF : sram[sram_a[15:0]];
    always @(posedge clk100) begin    // the WE pulse of the top lies in the slot after the request
        if (sram_we_slot[0] && sram_dq_oe) sram[sram_a[15:0]][7:0]  <= sram_dq_o[7:0];
        if (sram_we_slot[1] && sram_dq_oe) sram[sram_a[15:0]][15:8] <= sram_dq_o[15:8];
    end
    integer i;
    initial for (i = 0; i < 65536; i = i + 1) sram[i] = 16'h0000;

    x16_vram_sram vs (
        .clk100(clk100), .clk25(clk25), .reset(reset),
        .v_addr(vram_addr), .v_wrdata(vram_wrdata), .v_mask(vram_mask), .v_write(vram_write), .v_req(vram_req),
        .v_rddata(vram_rddata), .v_busy(vram_busy),
        .sram_a(sram_a), .sram_dq_o(sram_dq_o), .sram_dq_oe(sram_dq_oe), .sram_oe_n(sram_oe_n),
        .sram_we_slot(sram_we_slot), .sram_dq_i(sram_dq_i)
    );
endmodule
`default_nettype wire
