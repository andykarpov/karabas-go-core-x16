`timescale 1ns / 1ps
`default_nettype wire

/*
 Commander X16 core for Karabas Mini before rev.G (HDMI, sigma-delta audio, PCM1808). Made by
 tools/mktops.py from karabas_minig_top.v (do not edit: change that one and run it): the same except
 the pins, the MCU link (MCU_SCK not on a clock pin), the audio (AUDIO_L / AUDIO_R) and the SAM2695
 clock.
 x16_machine (the machine of vinej/X16_Mister + VERA, rtl/karabas) with the board glue of
 karabas-go-modules.

 Clocks: two PLLs (two families, as on the X16 VERA has its own crystal):
   pll_v (CLK_50MHZ, VCO 1000 MHz): clk_vera 25 MHz (VERA, 640 x 480 at 59.5 Hz, the OSD, HDMI, the
          audio, the ADC / DAC), clk_sram 100 MHz (x16_vram_sram: rising edges aligned with clk_vera),
          clk_hdmi / clk_hdmi_n 125 MHz (the serialiser), clk_40 (the input of pll_s)
   pll_s (clk_40, VCO 480 MHz): clk_sys 96 MHz (the CPU side of the machine: cpu_ce = 8 MHz, the SDRAM),
          clk_bus 48 MHz (kg_mcu2, the loader, the HID formats, the SD image card), clk_8 (FT_CLK_OUT),
          clk_sdr 96 MHz at 315 degrees (SDR_CLK through an ODDR2: the chip samples 1.3 ns before the
          next edge of clk_sys; the read data is in at the second edge after CL)
   The paths between the families are TIG (VERA takes the bus strobes through its synchronisers, the
   machine samples the read data once, the IRQ and the audio are synchronised).

 Memory: the CPU memory in the SDRAM (x16_sdram: ROM banks 0x400000, banked RAM 0x000000, low RAM
 0x800000, one access per CPU cycle); the VRAM (128 KB) in the SRAM (x16_vram_sram).
 The ROM: the user's rom.bin (the X16 ROM is not ours to ship), FL slot 0 (/x16/rom.bin, autoload) ->
 the SDRAM at 0x400000; the machine stays in reset until a ROM is in.

 SD: the OSD item "SD card": Slot = the second SD slot of the board on the SPI of VERA (the MCU does
 not use SD2 in this core); Image = an image file (F slot 1) on x16_sd_card (the card of core-ql) on
 the mounter of kg_mcu2, VERA's SPI registers answered by the machine.

 Input: the PS/2 set 2 bytes, the mouse and the pads of kg_mcu2 (x16_hid) -> the SMC of the machine;
 the clock of the firmware (rtc_mode 3, x16_rtc) -> its RTC.

 Serial card: UART 0 ($9FE0) <-> the ESP module (UART_*), with OSD Wi-Fi = On; UART 1 ($9FE8, the MIDI
 card: 16 MHz crystal, divisor 32 = 31250 baud) -> MIDI_TX.

 Sound: VERA (PSG + PCM) + YM2151 + the ADC (the line in and the SAM2695) -> PCM5102, HDMI (48 kHz);
 the peaks of the mix to the mcu (AUX). The X16 has no tape: TAPE_OUT 0. FT_CLK_OUT 8 MHz.

 Soft switches (the "index" of the items of core.json):
   0 ROM (FL slot 0)   1 SD image (F slot 1)   2 SD card (Slot / Image)   3 CPU (65C816 / 65C02)
   4 Wi-Fi (Off / On)   5 Reset (F12)   6 Cartridge (FL slot 2: .crt / .bin)   7 Cart banks (By cart / All RAM)
   8 Eject cart

 Cartridge: x16_cart_ld (banks 32-255 zeroed, then a raw ROM image or a typed .crt with its RAM banks
 writable, volatile); the machine restarts into it. NVRAM: the 89 bytes of the RTC SRAM (the KERNAL
 settings) in /x16/saves/x16.sav (x16_nvram: kg_bk_ram, img slot 3, core.json loader save_name).
*/

module karabas_mini_top (
	input wire CLK_50MHZ,

	inout wire UART_RX,
	inout wire UART_TX,
	inout wire UART_CTS,
	inout wire ESP_RESET_N,
	inout wire ESP_BOOT_N,

	output wire [20:0] MA,
	inout wire [15:0] MD,
	output wire [1:0] MWR_N,
	output wire [1:0] MRD_N,

	output wire [1:0] SDR_BA,
	output wire [12:0] SDR_A,
	output wire SDR_CLK,
	output wire [1:0] SDR_DQM,
	output wire SDR_WE_N,
	output wire SDR_CAS_N,
	output wire SDR_RAS_N,
	inout wire [15:0] SDR_DQ,

	output wire SD_CS_N,
	output wire SD_CLK,
	output wire SD_DI,
	input wire SD_DO,
	input wire SD_DET_N,

	input wire [7:0] VGA_R,
	input wire [7:0] VGA_G,
	input wire [7:0] VGA_B,
	input wire VGA_HS,
	input wire VGA_VS,

	output wire [3:0] TMDS_P,
	output wire [3:0] TMDS_N,

	output wire FT_SPI_CS_N,
	output wire FT_SPI_SCK,
	input wire FT_SPI_MISO,
	output wire FT_SPI_MOSI,
	input wire FT_INT_N,
	input wire FT_CLK,
	input wire FT_DE,
	input wire FT_AUDIO,
	input wire FT_DISP,
	output wire FT_RESET,
	output wire FT_CLK_OUT,

	output wire [2:0] WA,
	output wire [1:0] WCS_N,
	output wire WRD_N,
	output wire WWR_N,
	output wire WRESET_N,
	inout wire [15:0] WD,

	output wire TAPE_OUT,
	input wire TAPE_IN,

	output wire AUDIO_L,
	output wire AUDIO_R,

	output wire ADC_CLK,
	inout wire ADC_BCK,
	inout wire ADC_LRCK,
	input wire ADC_DOUT,

	input wire MCU_CS_N,
	input wire MCU_SCK,
	inout wire MCU_MOSI,
	output wire MCU_MISO,
	inout wire [3:0] MCU_IO, // [1] INT of link v2, [2] sd2 cs_n, [3] ft cs_n

	output wire MIDI_TX,

	output wire MIDI_CLK,
	output wire MIDI_RESET_N,

	output wire FLASH_CS_N,
	input wire FLASH_DO,
	output wire FLASH_DI,
	output wire FLASH_SCK,
	output wire FLASH_WP_N,
	output wire FLASH_HOLD_N
);

// ------------------------------------------------------------------ unused

assign WA = 3'b000;
assign WCS_N = 2'b11;
assign WRD_N = 1'b1;
assign WWR_N = 1'b1;
assign WRESET_N = 1'b1;
assign WD = 16'bz;
assign TAPE_OUT = 1'b0;
assign FLASH_DI = 1'b1;
assign FLASH_SCK = 1'b0;
assign FLASH_WP_N = 1'b1;
assign FLASH_HOLD_N = 1'b1;

// ------------------------------------------------------------------ clocks

wire [5:0] pv;
wire pv_locked;
kg_pll #(
	.CLKIN_PERIOD(20.0),
	.DIVCLK_DIVIDE(1),
	.CLKFBOUT_MULT(20),                        // VCO 1000 MHz
	.CLKOUT0_DIVIDE(40),                       // 25 MHz
	.CLKOUT1_DIVIDE(10),                       // 100 MHz
	.CLKOUT2_DIVIDE(8),                        // 125 MHz
	.CLKOUT3_DIVIDE(8), .CLKOUT3_PHASE(180.0), // 125 MHz inverted
	.CLKOUT4_DIVIDE(25),                       // 40 MHz -> pll_s (its PFD needs 19 MHz at least)
	.IBUFG(1),
	.BUFG_MASK(6'b011111)
) pll_v (
	.clk_in(CLK_50MHZ),
	.rst(1'b0),
	.clk_out(pv),
	.locked(pv_locked)
);
wire clk_vera = pv[0], clk_sram = pv[1], clk_hdmi = pv[2], clk_hdmi_n = pv[3], clk_40 = pv[4];

wire [5:0] ps;
wire ps_locked;
kg_pll #(
	.CLKIN_PERIOD(25.0),
	.DIVCLK_DIVIDE(1),
	.CLKFBOUT_MULT(12),                        // VCO 480 MHz
	.CLKOUT0_DIVIDE(5),                        // 96 MHz
	.CLKOUT1_DIVIDE(10),                       // 48 MHz
	.CLKOUT2_DIVIDE(60),                       // 8 MHz
	.CLKOUT3_DIVIDE(5), .CLKOUT3_PHASE(315.0), // 96 MHz for SDR_CLK
	.IBUFG(0),
	.BUFG_MASK(6'b001111)
) pll_s (
	.clk_in(clk_40),
	.rst(~pv_locked),
	.clk_out(ps),
	.locked(ps_locked)
);
wire clk_sys = ps[0], clk_bus = ps[1], clk_8 = ps[2], clk_sdr = ps[3];

wire areset_async = ~(pv_locked & ps_locked);
wire areset, areset_bus, areset_vera;
kg_sync #(.W(1), .STAGES(3), .INIT(1'b1)) sync_rst (.clk(clk_sys), .d(areset_async), .q(areset));
kg_sync #(.W(1), .STAGES(3), .INIT(1'b1)) sync_rst_bus (.clk(clk_bus), .d(areset_async), .q(areset_bus));
kg_sync #(.W(1), .STAGES(3), .INIT(1'b1)) sync_rst_vera (.clk(clk_vera), .d(areset_async), .q(areset_vera));

assign ESP_RESET_N = 1'bz;
assign ESP_BOOT_N = 1'bz;

// the SAM2695 synth (the MIDI card of the X16 on UART 1 -> MIDI_TX): 12 MHz (clk_bus / 4), out of reset
// after the PLLs locked
reg [1:0] midi_div = 2'd0;
always @(posedge clk_bus) midi_div <= midi_div + 2'd1;
assign MIDI_CLK = midi_div[1];
assign MIDI_RESET_N = ~areset_bus;
assign FT_RESET = 1'b1;

// the clock of the FT812 (it must always have one): 8 MHz
ODDR2 oddr_ft_clk (.Q(FT_CLK_OUT), .C0(clk_8), .C1(~clk_8), .CE(1'b1), .D0(1'b1), .D1(1'b0), .R(1'b0), .S(1'b0));

// ------------------------------------------------------------------ MCU

// MCU_SCK is not on a clock pin before rev.G (CLOCK_DEDICATED_ROUTE = FALSE in the ucf)
wire mcu_sck = MCU_SCK, mcu_sck_ibufg = MCU_SCK;

wire mcu_int;
assign MCU_IO[1] = mcu_int;
assign MCU_IO[0] = 1'bz;
assign MCU_IO[3:2] = 2'bzz;

wire matrix_cmd_wr;
wire [23:0] matrix_cmd;
wire [7:0] ps2_code, ms_x, ms_y, ms_z, ms_b;
wire ps2_kind, ps2_wr, ms_wr;
wire [15:0] joy_l16, joy_r16;
wire [1:0] ld_kind;
wire [7:0] ld_slot;
wire [7:0] ld_data;
wire [31:0] ld_addr;
wire ld_active, ld_wr, ld_ready;
wire dvi_only;
wire ft_cs_n, ft_mosi, ft_spi_on;
wire [9*8-1:0] sw;
wire osd_wr, osd_en, osd_zoom;
wire [11:0] osd_waddr;
wire [7:0] osd_wdata;
wire [23:0] osd_fg, osd_bg;
wire [1:0] osd_alpha, osd_place;
wire [4:0] osd_px, osd_ph;
wire [3:0] osd_py;
wire [5:0] osd_pw;
wire [7:0] rtc_a, rtc_do;
wire [7:0] sdc_img_mounted;
wire [63:0] sdc_img_size;
wire sdc_busy, sdc_done, sdc_in_strobe;
wire [2:0] sdc_slot;
wire [8:0] sdc_byte_addr;
wire [7:0] sdc_in_data, card_byte_out;
wire card_rd, card_wr;
wire [31:0] card_lba;
wire sdc_error;
wire [7:0] img_flush, nv_sdc_rd, nv_sdc_wr, nv_byte_out, bk_kind, bk_result;
wire [31:0] nv_sdc_sector, bk_size;
reg [15:0] dbg_addr = 16'd0, dbg_data = 16'd0;   // debug values (see below)
wire bk_mount, bk_flushed;

kg_mcu2 #(
	.CAPS(16'h0012),     // bit 4: the core drives LD_READY; bit 1: backup RAM (x16.sav of x16_nvram)
	.SW_N(9),
	.CS_FILTER(3),
	.ENABLE_OSD(1),
	.ENABLE_IMG(1),      // the SD image (F slot 1)
	.ENABLE_RTC(1),      // the clock: rtc_mode 3, see x16_rtc
	.ENABLE_AUX(1),      // MATRIX_CMD: the audio peaks
	.ENABLE_FT(1),
	.ENABLE_SD2(0)       // the second card belongs to the core (VERA)
) mcu (
	.CLK(clk_bus),
	.N_RESET(~areset_bus),

	.MCU_SCK(mcu_sck),
	.MCU_MOSI(MCU_MOSI),
	.MCU_MISO(MCU_MISO),
	.MCU_SS(MCU_CS_N),
	.MCU_INT(mcu_int),
	.MCU_SPI_FT_SS(MCU_IO[3]),
	.MCU_SPI_SD2_SS(MCU_IO[2]),

	.SW(sw), .SW_WR(), .SW_INDEX(), .SW_VALUE(), .HW_ID(), .DVI_ONLY(dvi_only), .CORE_BUILD(), .FW_BUILD(),
	.BUSY(), .BTNS(), .RELOAD_REQ(1'b0), .RELOAD_CORE(8'd0),

	.KBD(), .KBD_WR(), .PS2_CODE(ps2_code), .PS2_KIND(ps2_kind), .PS2_WR(ps2_wr),
	.MS_X(ms_x), .MS_Y(ms_y), .MS_Z(ms_z), .MS_B(ms_b), .MS_WR(ms_wr),
	.JOY_L(joy_l16), .JOY_R(joy_r16), .JOY_WR(),
	.PS2_CMD(16'h0000), .PS2_CMD_WR(1'b0),

	.LD_KIND(ld_kind), .LD_SLOT(ld_slot), .LD_SIZE(), .LD_EXT(), .LD_START(), .LD_ACTIVE(ld_active), .LD_END(),
	.LD_ADDR(ld_addr), .LD_DATA(ld_data), .LD_WR(ld_wr), .LD_READY(ld_ready),

	.OSD_WR(osd_wr), .OSD_WADDR(osd_waddr), .OSD_WDATA(osd_wdata), .OSD_EN(osd_en),
	.OSD_FG(osd_fg), .OSD_BG(osd_bg), .OSD_ALPHA(osd_alpha), .OSD_PX(osd_px), .OSD_PY(osd_py),
	.OSD_PW(osd_pw), .OSD_PH(osd_ph), .OSD_PLACE(osd_place), .OSD_ZOOM(osd_zoom),

	.SDC_IMG_MOUNTED(sdc_img_mounted), .SDC_IMG_SIZE(sdc_img_size),
	.SDC_RD(nv_sdc_rd | { 6'd0, card_rd, 1'b0 }), .SDC_WR(nv_sdc_wr | { 6'd0, card_wr, 1'b0 }),
	.SDC_SECTOR((|nv_sdc_rd || |nv_sdc_wr) ? nv_sdc_sector : card_lba),
	.SDC_BUSY(sdc_busy), .SDC_DONE(sdc_done), .SDC_ERROR(sdc_error), .SDC_SLOT(sdc_slot),
	.SDC_BYTE_IN_STROBE(sdc_in_strobe), .SDC_BYTE_ADDR(sdc_byte_addr),
	.SDC_BYTE_IN_DATA(sdc_in_data), .SDC_BYTE_OUT_DATA(sdc_slot == 3'd3 ? nv_byte_out : card_byte_out),
	.IMG_WP(), .IMG_PHYS_WR(), .IMG_PHYS(), .IMG_FLUSH(img_flush), .FDD_CHNG_WR(), .FDD_CHNG(),
	.FDD_CHNG_REQ(1'b0), .FDD_CHNG_DS(2'd0),
	.BK_MOUNT(bk_mount), .BK_FLUSHED(bk_flushed), .BK_SLOT(3'd3), .BK_SIZE(bk_size),
	.BK_KIND(bk_kind), .BK_RESULT(bk_result),
	.IMG_ACTIVE(),

	.PORT_OUT_DATA(), .PORT_OUT_WR(), .PORT_OUT_READY(4'b1111), .PORT_IN_DATA(32'd0), .PORT_IN_WR(4'd0),
	.PORT_CFG(128'd0), .PORT_IN_FULL(), .PORT_STAT(), .PORT_STAT_WR(),
	.RTC_A(rtc_a), .RTC_DI(8'd0), .RTC_CS(1'b0), .RTC_WR_N(1'b1), .RTC_DO(rtc_do),
	.MATRIX_CMD(matrix_cmd), .MATRIX_CMD_WR(matrix_cmd_wr), .DEBUG_ADDR(dbg_addr), .DEBUG_DATA(dbg_data),

	.FT_SPI_ON(ft_spi_on), .FT_VGA_ON(), .FT_RESET(), .FT_SCK(), .FT_MOSI(ft_mosi), .FT_MISO(FT_SPI_MISO),
	.FT_CS_N(ft_cs_n),
	.SD2_SCK(), .SD2_MOSI(), .SD2_MISO(1'b1), .SD2_CS_N()
);

assign FT_SPI_CS_N = ft_spi_on ? ft_cs_n : 1'b1;
assign FT_SPI_SCK = ft_spi_on ? mcu_sck_ibufg : 1'b1;
assign FT_SPI_MOSI = ft_spi_on ? ft_mosi : 1'b1;

// ------------------------------------------------------------------ soft switches (clk_bus)

wire sw_sd_img = sw[2*8];
wire sw_c02 = sw[3*8];
wire sw_wifi = sw[4*8];
wire sw_reset = sw[5*8];
wire sw_all_ram = sw[7*8];
wire sw_eject = sw[8*8];

// ------------------------------------------------------------------ input, clock

wire [10:0] ps2_key;
wire [24:0] ps2_mouse;
wire [7:0] ps2_wheel;
wire [11:0] joy1, joy2;
x16_hid hid (
	.clk(clk_bus),
	.ps2_code(ps2_code), .ps2_kind(ps2_kind), .ps2_wr(ps2_wr),
	.ms_x(ms_x), .ms_y(ms_y), .ms_z(ms_z), .ms_b(ms_b), .ms_wr(ms_wr),
	.joy_l(joy_l16), .joy_r(joy_r16),
	.ps2_key(ps2_key), .ps2_mouse(ps2_mouse), .ps2_wheel(ps2_wheel), .joy1(joy1), .joy2(joy2)
);

wire [64:0] rtc;
x16_rtc rtc_conv (.clk(clk_bus), .rtc_a(rtc_a), .rtc_do(rtc_do), .rtc(rtc));

// ------------------------------------------------------------------ the ROM (FL slot 0), the cartridge (FL slot 2) -> SDRAM

// the bytes of kg_mcu2 (clk_bus) into clk_sys (2:1, the same PLL): ld_wr is two clk_sys long
reg ld_wr_d = 1'b0;
always @(posedge clk_sys) ld_wr_d <= ld_wr;
wire ld_wr_sys = ld_wr && !ld_wr_d;
wire rom_wr = ld_wr_sys && ld_kind == 2'd2 && ld_slot == 8'd0 && ld_addr[31:19] == 13'd0;   // 512 KB
wire cart_active = ld_active && ld_kind == 2'd2 && ld_slot == 8'd2;
wire sdr_ld_busy;

// the cartridge: zero banks 32-255, a raw image or a typed .crt (x16_cart_ld); Eject zeroes them
reg eject_d = 1'b0;
always @(posedge clk_sys) eject_d <= sw_eject;
wire cart_s_wr, cart_ready, cart_busy;
wire [24:0] cart_s_addr;
wire [7:0] cart_s_data;
wire [7:0] cart_bank;
wire cart_bank_wr;
x16_cart_ld cart (
	.clk(clk_sys), .active(cart_active), .eject(sw_eject && !eject_d),
	.wr(ld_wr_sys && cart_active), .off(ld_addr[31:23] == 9'd0 ? ld_addr[22:0] : 23'h7FFFFF), .data(ld_data),
	.ready(cart_ready), .busy(cart_busy),
	.s_wr(cart_s_wr), .s_addr(cart_s_addr), .s_data(cart_s_data), .s_busy(sdr_ld_busy),
	.rd_bank(cart_bank), .rd_wr(cart_bank_wr)
);
assign ld_ready = !sdr_ld_busy && cart_ready;

// the machine in reset: the PLLs, the Reset item, while the ROM loads, until a ROM is in, while the
// cartridge loads, while the NVRAM file is read; then 4096 clocks more
wire rom_active = ld_active && ld_kind == 2'd2 && ld_slot == 8'd0;
reg rom_in = 1'b0;
reg rom_active_d = 1'b0;
reg [11:0] rst_cnt = 12'd0;
reg m_reset = 1'b1;
wire nv_busy_sys;
always @(posedge clk_sys) begin
	rom_active_d <= rom_active;
	if (rom_active_d && !rom_active) rom_in <= 1'b1;
	if (areset || sw_reset || rom_active || !rom_in || sdr_ld_busy || cart_busy || nv_busy_sys)
		rst_cnt <= 12'd0;
	else if (rst_cnt != 12'hFFF)
		rst_cnt <= rst_cnt + 12'd1;
	m_reset <= rst_cnt != 12'hFFF;
end

// the NVRAM file (x16_nvram, img slot 3): asked for after every FL load (the ROM, a cartridge): the
// firmware flushes and closes the save before each FL file (core_ioctl_send: bk_flush, bk_close), so
// the core asks again when the load ended (the file is read back into the RTC: the same bytes)
reg fl_active_d = 1'b0;
wire fl_active = ld_active && ld_kind == 2'd2;
always @(posedge clk_bus) fl_active_d <= fl_active;
wire nv_start = fl_active_d && !fl_active;
wire nv_busy, nv_snoop_we, nv_we, nv_mounted;
wire [6:0] nv_snoop_addr, nv_addr;
wire [7:0] nv_snoop_data, nv_wdata;
x16_nvram #(.SLOT(3'd3), .CLK_HZ(48000000)) nvram (
	.clk(clk_sys), .clk_bus(clk_bus), .reset(areset_bus), .start(nv_start),
	.busy(nv_busy), .mounted(nv_mounted),
	.nv_we(nv_we), .nv_addr(nv_addr), .nv_wdata(nv_wdata),
	.nv_snoop_we(nv_snoop_we), .nv_snoop_addr(nv_snoop_addr), .nv_snoop_data(nv_snoop_data),
	.sdc_img_mounted(sdc_img_mounted), .sdc_img_size(sdc_img_size), .sdc_rd(nv_sdc_rd), .sdc_wr(nv_sdc_wr),
	.sdc_sector(nv_sdc_sector), .sdc_busy(sdc_busy), .sdc_done(sdc_done), .sdc_error(sdc_error),
	.sdc_slot(sdc_slot), .sdc_byte_in_strobe(sdc_in_strobe), .sdc_byte_addr(sdc_byte_addr),
	.sdc_byte_in_data(sdc_in_data), .sdc_byte_out_data(nv_byte_out), .img_flush(img_flush),
	.bk_mount(bk_mount), .bk_flushed(bk_flushed), .bk_size(bk_size), .bk_kind(bk_kind), .bk_result(bk_result)
);
kg_sync #(.W(1), .STAGES(2), .INIT(1'b1)) sync_nv_busy (.clk(clk_sys), .d(nv_busy), .q(nv_busy_sys));

// ------------------------------------------------------------------ the machine

wire [24:0] mem_addr;
wire mem_req, mem_we, mem_ready;
wire [7:0] mem_wdata, mem_rdata;
wire [3:0] cpu_phase;
wire [14:0] vram_addr;
wire [31:0] vram_wrdata, vram_rddata;
wire [7:0] vram_mask;
wire vram_write, vram_req, vram_busy;
wire [3:0] vga_r, vga_g, vga_b;
wire vga_hs, vga_vs, vga_de;
wire [15:0] vera_l, vera_r, ym_l, ym_r;
wire spi_sck, spi_mosi, spi_cs_n;
wire sdi_cs, sdi_tx_stb;
wire [7:0] sdi_tx_data, sdi_rx_data;
wire uart0_txd, uart0_rts, uart1_txd;
wire [15:0] cpu_pc;

x16_machine machine (
	.clk_sys(clk_sys), .reset(m_reset), .clk_vera(clk_vera),
	.cpu_65c02(sw_c02), .cart_all_ram(sw_all_ram), .cart_bank(cart_bank), .cart_bank_wr(cart_bank_wr),
	.mem_addr(mem_addr), .mem_req(mem_req), .mem_we(mem_we), .mem_wdata(mem_wdata),
	.mem_rdata(mem_rdata), .mem_ready(mem_ready), .cpu_phase(cpu_phase),
	.vram_addr(vram_addr), .vram_wrdata(vram_wrdata), .vram_wrnibblesel(vram_mask),
	.vram_write(vram_write), .vram_rddata(vram_rddata), .vram_req(vram_req), .vram_busy(vram_busy),
	.vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b), .vga_hs(vga_hs), .vga_vs(vga_vs), .vga_de(vga_de),
	.vera_audio_l(vera_l), .vera_audio_r(vera_r), .ym_audio_l(ym_l), .ym_audio_r(ym_r),
	.sd_img(sw_sd_img), .spi_sck(spi_sck), .spi_mosi(spi_mosi), .spi_miso(SD_DO), .spi_cs_n(spi_cs_n),
	.sdi_cs(sdi_cs), .sdi_tx_stb(sdi_tx_stb), .sdi_tx_data(sdi_tx_data), .sdi_rx_data(sdi_rx_data),
	.ps2_key(ps2_key), .ps2_mouse(ps2_mouse), .ps2_wheel(ps2_wheel), .joy1(joy1), .joy2(joy2),
	.rtc(rtc), .nv_we(nv_we), .nv_addr(nv_addr), .nv_wdata(nv_wdata),
	.nv_snoop_we(nv_snoop_we), .nv_snoop_addr(nv_snoop_addr), .nv_snoop_data(nv_snoop_data), .nv_dirty_toggle(),
	.uart0_rxd(sw_wifi ? UART_RX : 1'b1), .uart0_txd(uart0_txd), .uart0_cts(1'b0), .uart0_rts(uart0_rts),
	.uart1_rxd(1'b1), .uart1_txd(uart1_txd), .uart1_cts(1'b0), .uart1_rts(),
	.act_led(), .cpu_pc(cpu_pc)
);

// the ESP module: UART 0 with OSD Wi-Fi = On (UART_CTS = our RTS, low = send)
assign UART_RX = 1'bz;
assign UART_TX = sw_wifi ? uart0_txd : 1'b1;
assign UART_CTS = sw_wifi ? uart0_rts : 1'b1;
// the MIDI card
assign MIDI_TX = uart1_txd;

// debug values for the firmware log (debug=1, logged when they change): the PC of the CPU every
// ~0.35 s and the reset sources of the machine
reg [23:0] dbg_cnt = 24'd0;
always @(posedge clk_bus) begin
	dbg_cnt <= dbg_cnt + 24'd1;
	if (dbg_cnt == 24'd0) begin
		dbg_addr <= cpu_pc;
		dbg_data <= { 7'd0, m_reset, cart_busy, nv_busy, rom_in, cart_active, sdr_ld_busy, nv_mounted, ld_active, sw_reset };
	end
end

// ------------------------------------------------------------------ SDRAM (clk_sys)

wire [15:0] sdr_dq_o;
wire sdr_dq_oe, sdr_cs_n;
x16_sdram sdram (
	.clk(clk_sys), .init(areset), .phase(cpu_phase),
	.mem_req(mem_req), .mem_addr(mem_addr), .mem_we(mem_we), .mem_wdata(mem_wdata),
	.mem_rdata(mem_rdata), .mem_ready(mem_ready),
	.ld_wr(rom_wr | cart_s_wr), .ld_addr(cart_s_wr ? cart_s_addr : { 6'b001000, ld_addr[18:0] }),
	.ld_data(cart_s_wr ? cart_s_data : ld_data), .ld_busy(sdr_ld_busy),
	.sdr_a(SDR_A), .sdr_ba(SDR_BA), .sdr_cs_n(sdr_cs_n), .sdr_ras_n(SDR_RAS_N), .sdr_cas_n(SDR_CAS_N),
	.sdr_we_n(SDR_WE_N), .sdr_dqm(SDR_DQM), .sdr_dq_o(sdr_dq_o), .sdr_dq_oe(sdr_dq_oe), .sdr_dq_i(SDR_DQ)
);
assign SDR_DQ = sdr_dq_oe ? sdr_dq_o : 16'bz;
// FLASH_CS_N (T3) is the SDRAM /CS of Mini G2 (rev G: tied low on the board)
assign FLASH_CS_N = sdr_cs_n;
ODDR2 oddr_sdr_clk (.Q(SDR_CLK), .C0(clk_sdr), .C1(~clk_sdr), .CE(1'b1), .D0(1'b1), .D1(1'b0), .R(1'b0), .S(1'b0));

// ------------------------------------------------------------------ VRAM on the SRAM (clk_sram)

wire [15:0] sram_dq_o;
wire sram_dq_oe, sram_oe_n;
wire [1:0] sram_we_slot, sram_we_next;
x16_vram_sram vsram (
	.clk100(clk_sram), .clk25(clk_vera), .reset(areset_vera),
	.v_addr(vram_addr), .v_wrdata(vram_wrdata), .v_mask(vram_mask), .v_write(vram_write), .v_req(vram_req),
	.v_rddata(vram_rddata), .v_busy(vram_busy),
	.sram_a(MA), .sram_dq_o(sram_dq_o), .sram_dq_oe(sram_dq_oe), .sram_oe_n(sram_oe_n),
	.sram_we_slot(sram_we_slot), .sram_we_next(sram_we_next), .sram_dq_i(MD)
);
assign MD = sram_dq_oe ? sram_dq_o : 16'bz;
assign MRD_N = { sram_oe_n, sram_oe_n };
// WE: low from the middle of the first clock of the slot pair to the middle of the second
ODDR2 #(.DDR_ALIGNMENT("C0"), .SRTYPE("ASYNC")) oddr_we0 (.Q(MWR_N[0]), .C0(clk_sram), .C1(~clk_sram), .CE(1'b1),
	.D0(~sram_we_slot[0]), .D1(~sram_we_next[0]), .R(1'b0), .S(1'b0));
ODDR2 #(.DDR_ALIGNMENT("C0"), .SRTYPE("ASYNC")) oddr_we1 (.Q(MWR_N[1]), .C0(clk_sram), .C1(~clk_sram), .CE(1'b1),
	.D0(~sram_we_slot[1]), .D1(~sram_we_next[1]), .R(1'b0), .S(1'b0));

// ------------------------------------------------------------------ SD

// Slot: VERA's SPI on the pins (clk_vera). Image: the card model on the mounter (clk_bus)
assign SD_CLK = spi_sck;
assign SD_DI = spi_mosi;
assign SD_CS_N = spi_cs_n;

// the strobes of the machine (clk_sys) into clk_bus: toggles (the same PLL)
reg tx_t = 1'b0;
always @(posedge clk_sys) if (sdi_tx_stb) tx_t <= ~tx_t;
reg tx_t_b = 1'b0, cs_b = 1'b0;
reg [7:0] tx_b = 8'hFF;
always @(posedge clk_bus) begin
	tx_t_b <= tx_t;
	cs_b <= sdi_cs;
	tx_b <= sdi_tx_data;
end
wire card_d_wr = tx_t_b != tx_t;
wire card_cs_wr = cs_b != sdi_cs;
x16_sd_card card (
	.clk(clk_bus),
	.reset(areset_bus),
	.cs_wr(card_cs_wr),
	.d_wr(card_d_wr && !card_cs_wr),
	.din(card_cs_wr ? { 7'd0, sdi_cs } : sdi_tx_data),
	.dout(sdi_rx_data),
	.img_mounted(sdc_img_mounted[1]),
	.img_size(sdc_img_size[31:0]),
	.hd_rd(card_rd),
	.hd_wr(card_wr),
	.hd_lba(card_lba),
	.hd_busy(sdc_busy && sdc_slot == 3'd1),
	.hd_done(sdc_done && sdc_slot == 3'd1),
	.hd_byte_in_strobe(sdc_in_strobe && sdc_slot == 3'd1),
	.hd_byte_addr(sdc_byte_addr),
	.hd_byte_in_data(sdc_in_data),
	.hd_byte_out_data(card_byte_out)
);

// ------------------------------------------------------------------ video (clk_vera)

// VERA: 4 bits per colour, negative syncs -> the OSD wants positive ones
reg [23:0] vid_rgb = 24'd0;
reg vid_hs = 1'b0, vid_vs = 1'b0, vid_de = 1'b0;
always @(posedge clk_vera) begin
	vid_rgb <= { vga_r, vga_r, vga_g, vga_g, vga_b, vga_b };
	vid_hs <= ~vga_hs;
	vid_vs <= ~vga_vs;
	vid_de <= vga_de;
end

wire [23:0] osd_rgb;
wire osd_hs, osd_vs, osd_de;
kg_l2_osd_overlay osd (
	.wclk(clk_bus),
	.osd_wr(osd_wr), .osd_waddr(osd_waddr), .osd_wdata(osd_wdata), .osd_en(osd_en),
	.osd_fg(osd_fg), .osd_bg(osd_bg), .osd_alpha(osd_alpha), .osd_px(osd_px), .osd_py(osd_py),
	.osd_pw(osd_pw), .osd_ph(osd_ph), .osd_place(osd_place), .osd_zoom(osd_zoom),
	.icon_on(8'd0), .icon_act(8'd0),
	.clk(clk_vera),
	.rgb_i(vid_rgb), .hs_i(vid_hs), .vs_i(vid_vs), .de_i(vid_de),
	.rgb_o(osd_rgb), .hs_o(osd_hs), .vs_o(osd_vs), .de_o(osd_de)
);

// ------------------------------------------------------------------ audio (clk_vera)

// the YM2151 samples (clk_sys, another family): taken when two samples in a row agree
reg [15:0] ym_l1 = 16'd0, ym_r1 = 16'd0, ym_l2 = 16'd0, ym_r2 = 16'd0, ym_lv = 16'd0, ym_rv = 16'd0;
always @(posedge clk_vera) begin
	ym_l1 <= ym_l; ym_r1 <= ym_r;
	ym_l2 <= ym_l1; ym_r2 <= ym_r1;
	if (ym_l1 == ym_l2) ym_lv <= ym_l2;
	if (ym_r1 == ym_r2) ym_rv <= ym_r2;
end

// the ADC (PCM1808: the line in and the MIDI synth SAM2695 of the board): i2s_transceiver is the master
// on clk_vera, BCK = 25 / 8 = 3.125 MHz, LRCK = BCK / 64 = 48.8 kHz; SCKI = 25 MHz = 512 fs
wire [23:0] adc_l, adc_r;
i2s_transceiver #(.mclk_sclk_ratio(8), .sclk_ws_ratio(64), .d_width(24)) adc (
	.reset_n(~areset_vera),
	.mclk(clk_vera),
	.sclk(ADC_BCK),
	.ws(ADC_LRCK),
	.sd_tx(),
	.sd_rx(ADC_DOUT),
	.l_data_tx(24'b0),
	.r_data_tx(24'b0),
	.l_data_rx(adc_l),
	.r_data_rx(adc_r)
);
ODDR2 oddr_adc (.Q(ADC_CLK), .C0(clk_vera), .C1(~clk_vera), .CE(1'b1), .D0(1'b1), .D1(1'b0), .R(1'b0), .S(1'b0));

function [15:0] sat16(input [17:0] v);
	sat16 = (v[17:15] == 3'b000 || v[17:15] == 3'b111) ? v[15:0] : v[17] ? 16'h8000 : 16'h7FFF;
endfunction
// full-scale VERA = full-scale YM, as the analog mixer of the X16 (and vinej's MiSTer top): VERA's mix
// is (PSG + PCM) / 2 already, so VERA x1 + YM / 2 + ADC / 4 (all signed, saturated)
wire [17:0] mix_l = { {2{vera_l[15]}}, vera_l } + { {3{ym_lv[15]}}, ym_lv[15:1] } + { {4{adc_l[23]}}, adc_l[23:10] };
wire [17:0] mix_r = { {2{vera_r[15]}}, vera_r } + { {3{ym_rv[15]}}, ym_rv[15:1] } + { {4{adc_r[23]}}, adc_r[23:10] };
reg [15:0] snd_l = 16'd0, snd_r = 16'd0;
always @(posedge clk_vera) begin
	snd_l <= sat16(mix_l);
	snd_r <= sat16(mix_r);
end

// no I2S DAC on this board: sigma-delta outputs into an RC filter, offset binary input
kg_sigma_delta_dac dac_l (.clk(clk_vera), .reset(areset_vera), .din({ ~snd_l[15], snd_l[14:0] }), .dout(AUDIO_L));
kg_sigma_delta_dac dac_r (.clk(clk_vera), .reset(areset_vera), .din({ ~snd_r[15], snd_r[14:0] }), .dout(AUDIO_R));

// the peaks of the mix to the mcu (the LED matrix / FT meters), in clk_bus. snd_* are in the other
// family: a copy taken every 256 clk_vera clocks with a toggle, taken in clk_bus after the toggle came
// through 2 FFs (the copy is stable then). Sampling snd_* straight tore the words: the ADC noise around
// 0 (0000 <-> FFFF) gave false full-scale peaks with silence on the output.
reg [7:0] pk_cnt = 8'd0;
reg pk_t = 1'b0;
reg [15:0] pk_vl = 16'd0, pk_vr = 16'd0;
always @(posedge clk_vera) begin
	pk_cnt <= pk_cnt + 8'd1;
	if (pk_cnt == 8'd0) begin pk_vl <= snd_l; pk_vr <= snd_r; pk_t <= ~pk_t; end
end
reg [2:0] pk_s = 3'd0;
reg [15:0] pk_l = 16'd0, pk_r = 16'd0;
always @(posedge clk_bus) begin
	pk_s <= { pk_s[1:0], pk_t };
	if (pk_s[2] ^ pk_s[1]) begin pk_l <= pk_vl; pk_r <= pk_vr; end
end
audio_peaks #(.PERIOD_BITS(19)) peaks (.clk(clk_bus), .audio_l(pk_l), .audio_r(pk_r), .cmd_wr(matrix_cmd_wr), .cmd(matrix_cmd));

// 48 kHz for hdmi_tx on clk_vera: + 6 per clock of 25 MHz, modulo 3125 (exact)
reg [11:0] aud_acc = 12'd0;
reg aud_stb = 1'b0;
reg [23:0] hdmi_l = 24'd0, hdmi_r = 24'd0;
always @(posedge clk_vera) begin
	aud_stb <= 1'b0;
	if (aud_acc >= 12'd3119) begin
		aud_acc <= aud_acc + 12'd6 - 12'd3125;
		aud_stb <= 1'b1;
		hdmi_l <= { snd_l, 8'd0 };
		hdmi_r <= { snd_r, 8'd0 };
	end else
		aud_acc <= aud_acc + 12'd6;
end

// ------------------------------------------------------------------ HDMI

reg dvi_only_v = 1'b0;
always @(posedge clk_vera) dvi_only_v <= dvi_only;

// negative syncs (640 x 480 at 60 Hz)
reg hdmi_hs = 1'b1, hdmi_vs = 1'b1, hdmi_de = 1'b0;
reg [23:0] hdmi_rgb = 24'd0;
always @(posedge clk_vera) begin
	hdmi_hs <= ~osd_hs;
	hdmi_vs <= ~osd_vs;
	hdmi_de <= osd_de;
	hdmi_rgb <= osd_rgb;
end

hdmi_tx #(.SAMPLE_FREQ(48000)) hdmi (
	.clk(clk_vera),
	.sclk(clk_hdmi),
	.sclk_n(clk_hdmi_n),
	.reset(areset_vera),
	.rgb(hdmi_rgb),
	.vsync(hdmi_vs),
	.hsync(hdmi_hs),
	.de(hdmi_de),
	.audio_en(~dvi_only_v),
	.audio_l(hdmi_l),
	.audio_r(hdmi_r),
	.audio_clk(aud_stb),
	.tx_clk_n(TMDS_N[3]),
	.tx_clk_p(TMDS_P[3]),
	.tx_d_n(TMDS_N[2:0]),
	.tx_d_p(TMDS_P[2:0])
);

endmodule
