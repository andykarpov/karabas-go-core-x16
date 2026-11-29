// karabas: the Commander X16 machine without the board: the body of the MiSTer top x16.sv of
// vinej/X16_Mister 3a22474 (upstream/x16_mister/x16.sv) without hps_io, PLL, SDRAM, sd_card,
// the VERA2 bitmap layer and the MiSTer video / audio framework.
//
// Clocks:
//   clk_sys  96 MHz: CPU (65C816 or 65C02) with one cycle per 12 clocks (cpu_ce = 8 MHz exactly),
//            VIAs, SMC, RTC, the 16550s, the YM2151 (phiM by a 3.579545 MHz NCO), the memory port.
//   clk_vera 25 MHz: VERA (its own clock family, as on the real board VERA has its own crystal).
//
// The CPU cycle: phase 0..11 of clk_sys; cpu_ce = phase 11 (the CPU registers take the cycle at the
// end of phase 11, a new address appears in phase 0). PHI2 = phases 5..11 (the half where the X16
// qualifies /RD /WR of VERA with PHI2). Every write side effect of this file is taken once per
// committed cycle (cpu_en = cpu_ce & cpu_rdy).
//
// Memory port (all CPU memory in the SDRAM of the board, byte addresses):
//   0x000000 + {ram_bank, a[12:0]}  banked RAM, 256 x 8 KB  ($A000-$BFFF)
//   0x400000 + {rom_bank, a[13:0]}  ROM banks 0-15 (system ROM, read only), 16-31 read $FF (not
//                                   requested), 32-255 cartridge (writes per cart_bank_wr)
//   0x800000 + a[15:0]              low RAM ($0000-$9EFF)
//   mem_req: one clock in phase 2 (registered at the end of phase 1: the CPU address settles in
//   ~17 ns) with mem_addr / mem_we / mem_wdata (held until the next request); mem_rdata must be valid
//   from phase 9 to the end of phase 11. mem_ready (sampled in phase 4): 0 = this cycle is repeated
//   (the CPU waits one cycle). cpu_phase tells the memory where the cycle is (also without a request).
//
// VRAM: the main_ram port of VERA (vram_*) in clk_vera, outside (x16_vram_sram on the SRAM).
// SD: sd_img = 0: VERA's own SPI (spi_*) to a card; 1: $9F3E / $9F3F are answered here and the
// bytes go to a card model on an image (sdi_*), VERA's SPI chip select stays off.

`default_nettype none

module x16_machine (
    input  wire        clk_sys,          // 96 MHz
    input  wire        reset,            // board reset (clk_sys)
    input  wire        clk_vera,         // 25 MHz

    // options (static, taken in reset)
    input  wire        cpu_65c02,        // 0 = 65C816 (default), 1 = 65C02
    input  wire        cart_all_ram,     // 1: banks 32-255 all writable
    output wire  [7:0] cart_bank,        // karabas: the ROM bank of the request (combinational) ...
    input  wire        cart_bank_wr,     // ... is a writable cartridge bank (typed .crt: a 256 x 1 RAM outside)

    // CPU memory (clk_sys)
    output reg  [24:0] mem_addr,
    output reg         mem_req,
    output reg         mem_we,
    output reg   [7:0] mem_wdata,
    input  wire  [7:0] mem_rdata,
    input  wire        mem_ready,
    output wire  [3:0] cpu_phase,

    // VRAM (clk_vera): VERA main_ram, 32K x 32
    output wire [14:0] vram_addr,
    output wire [31:0] vram_wrdata,
    output wire  [7:0] vram_wrnibblesel,
    output wire        vram_write,
    input  wire [31:0] vram_rddata,
    output wire        vram_req,
    input  wire        vram_busy,

    // video (clk_vera)
    output wire  [3:0] vga_r,
    output wire  [3:0] vga_g,
    output wire  [3:0] vga_b,
    output wire        vga_hs,
    output wire        vga_vs,
    output wire        vga_de,

    // audio: VERA PSG + PCM (clk_vera), YM2151 (clk_sys), signed 16 bit
    output wire [15:0] vera_audio_l,
    output wire [15:0] vera_audio_r,
    output reg  [15:0] ym_audio_l,
    output reg  [15:0] ym_audio_r,

    // SD
    input  wire        sd_img,
    output wire        spi_sck,          // clk_vera
    output wire        spi_mosi,
    input  wire        spi_miso,
    output wire        spi_cs_n,
    output reg         sdi_cs,           // image card (clk_sys): chip select (1 = selected)
    output reg         sdi_tx_stb,       // one clock: exchange the byte sdi_tx_data
    output reg   [7:0] sdi_tx_data,
    input  wire  [7:0] sdi_rx_data,      // the byte the card gave in the last exchange

    // HID (clk_sys), MiSTer hps_io formats (ps2_to_smc_bridge)
    input  wire [10:0] ps2_key,          // {toggle, pressed, extended, set 2 code}
    input  wire [24:0] ps2_mouse,        // {toggle, dy, dx, status}
    input  wire  [7:0] ps2_wheel,        // signed wheel delta with the same toggle
    input  wire [11:0] joy1,             // MiSTer joystick bits: R L D U, A B X Y L R Select Start
    input  wire [11:0] joy2,

    // RTC (clk_sys): MiSTer RTC word {toggle, weekday, year, month, date, hour, min, sec} BCD
    input  wire [64:0] rtc,
    input  wire        nv_we,            // NVRAM restore port of rtc_x16
    input  wire  [6:0] nv_addr,
    input  wire  [7:0] nv_wdata,
    output wire        nv_snoop_we,
    output wire  [6:0] nv_snoop_addr,
    output wire  [7:0] nv_snoop_data,
    output wire        nv_dirty_toggle,

    // the two 16550 of the serial card ($9FE0 / $9FE8), clk_sys
    input  wire        uart0_rxd,
    output wire        uart0_txd,
    input  wire        uart0_cts,
    output wire        uart0_rts,
    input  wire        uart1_rxd,
    output wire        uart1_txd,
    input  wire        uart1_cts,
    output wire        uart1_rts,

    output wire  [7:0] act_led,          // SMC activity LED value
    output wire [15:0] cpu_pc            // debug
);

    // ========================================================================
    // CPU cycle
    // ========================================================================
    reg [3:0] phase = 4'd0;
    always @(posedge clk_sys) phase <= (phase == 4'd11) ? 4'd0 : phase + 4'd1;
    wire cpu_ce = (phase == 4'd11);
    assign cpu_phase = phase;
    wire phi2   = (phase >= 4'd5);

    reg  cycle_ok = 1'b1;                       // mem_ready of this cycle (phase 4)
    always @(posedge clk_sys)
        if (phase == 4'd4) cycle_ok <= mem_ready;
    wire cpu_rdy = cycle_ok;
    wire cpu_en  = cpu_ce & cpu_rdy;            // one clock per committed CPU cycle
    wire commit  = cycle_ok & phi2;             // the PHI2 half of a committed cycle

    // ========================================================================
    // Resets
    // ========================================================================
    wire smc_reset_req, smc_nmi_req, smc_power_off_req;
    reg [11:0] smc_rst_stretch = 12'd0;         // ~42 us
    always @(posedge clk_sys)
        if (smc_reset_req | smc_power_off_req) smc_rst_stretch <= 12'hFFF;
        else if (smc_rst_stretch != 12'd0)     smc_rst_stretch <= smc_rst_stretch - 12'd1;

    reg        cpu02_sel = 1'b0;                // taken in reset
    reg  [7:0] cpusel_stretch = 8'd0;
    wire       cpusel_reset_hold = (cpusel_stretch != 8'd0);

    reg [1:0] cpu_rst_sync = 2'b00;
    wire sys_rst = reset | (smc_rst_stretch != 12'd0) | cpusel_reset_hold;
    always @(posedge clk_sys or posedge sys_rst)
        if (sys_rst) cpu_rst_sync <= 2'b00;
        else         cpu_rst_sync <= {cpu_rst_sync[0], 1'b1};
    wire cpu_reset_n = cpu_rst_sync[1];

    always @(posedge clk_sys) begin
        if (cpu_65c02 != cpu02_sel) cpusel_stretch <= 8'd255;
        else if (cpusel_stretch != 8'd0) cpusel_stretch <= cpusel_stretch - 8'd1;
        if (!cpu_reset_n) cpu02_sel <= cpu_65c02;
    end

    // ========================================================================
    // CPU
    // ========================================================================
    // the CPU outputs (raw: combinational from the CPU registers, settled ~17 ns after cpu_en) and the
    // bus of the machine: the same registered at the end of phase 1 (as a real bus: the machine never
    // sees the CPU combinationally, so no path runs from the machine through the CPU back into it;
    // only the memory request below takes the raw address, also at the end of phase 1)
    wire [15:0] raw_a;
    wire  [7:0] raw_do;
    wire        raw_rwn, raw_vpb, raw_bus_valid;
    reg  [15:0] cpu_a = 16'd0;
    reg   [7:0] cpu_do = 8'd0;
    reg         cpu_rwn = 1'b1, cpu_vpb = 1'b1, cpu_bus_valid = 1'b0;
    wire  [7:0] cpu_di;
    wire        cpu_sync;

    wire vera_irq_n, via1_irq_n, via2_irq_n, ym_irq_n;
    reg  [1:0] vera_irq_sync = 2'b11;
    always @(posedge clk_sys) vera_irq_sync <= {vera_irq_sync[0], vera_irq_n};
    wire cpu_irq_n = vera_irq_sync[1] & via1_irq_n & via2_irq_n & ym_irq_n;

    reg [7:0] smc_nmi_stretch = 8'd0;           // ~2 us, several CPU cycles
    always @(posedge clk_sys or negedge cpu_reset_n)
        if (!cpu_reset_n)                 smc_nmi_stretch <= 8'd0;
        else if (smc_nmi_req)             smc_nmi_stretch <= 8'd200;
        else if (smc_nmi_stretch != 8'd0) smc_nmi_stretch <= smc_nmi_stretch - 8'd1;
    wire cpu_nmi_n = (smc_nmi_stretch == 8'd0);

    wire [15:0] a816, pc816;
    wire  [7:0] do816;
    wire        rwn816, sync816, vpb816, bv816;
    p65c816_wrap u_cpu816 (
        .clk      (clk_sys),
        .enable   (cpu_en),
        .res_n    (cpu_reset_n & ~cpu02_sel),
        .irq_n    (cpu_irq_n),
        .nmi_n    (cpu_nmi_n),
        .rdy      (1'b1),
        .r_w_n    (rwn816),
        .sync     (sync816),
        .addr     (a816),
        .din      (cpu_di),
        .dout     (do816),
        .pc       (pc816),
        .emu_mode (),
        .i_flag   (),
        .vpb      (vpb816),
        .bus_valid(bv816)
    );

    wire [15:0] a02, pc02;
    wire  [7:0] do02, di02_wai;
    wire        rwn02, sync02, bv02, en02_wai;
    wai_shim u_wai02 (
        .sync   (sync02),
        .din_in (cpu_di),
        .irq_n  (cpu_irq_n),
        .nmi_n  (cpu_nmi_n),
        .rdy_in (cpu_en),
        .din_out(di02_wai),
        .rdy_out(en02_wai)
    );
    mj65c02_wrap u_cpu02 (
        .clk      (clk_sys),
        .enable   (en02_wai),
        .res_n    (cpu_reset_n & cpu02_sel),
        .irq_n    (cpu_irq_n),
        .nmi_n    (cpu_nmi_n),
        .rdy      (1'b1),
        .r_w_n    (rwn02),
        .sync     (sync02),
        .addr     (a02),
        .din      (di02_wai),
        .dout     (do02),
        .pc       (pc02),
        .bus_valid(bv02)
    );

    assign raw_a         = cpu02_sel ? a02    : a816;
    assign raw_do        = cpu02_sel ? do02   : do816;
    assign raw_rwn       = cpu02_sel ? rwn02  : rwn816;
    assign cpu_sync      = cpu02_sel ? sync02 : sync816;
    assign cpu_pc        = cpu02_sel ? pc02   : pc816;
    assign raw_vpb       = cpu02_sel ? 1'b1   : vpb816;
    assign raw_bus_valid = cpu02_sel ? bv02   : bv816;
    always @(posedge clk_sys)
        if (phase == 4'd1) begin
            cpu_a <= raw_a; cpu_do <= raw_do; cpu_rwn <= raw_rwn;
            cpu_vpb <= raw_vpb; cpu_bus_valid <= raw_bus_valid;
        end

    // ========================================================================
    // Address decoding (as x16.sv)
    // ========================================================================
    wire dec_valid  = cpu_bus_valid | ~cpu_rwn;
    wire kernal_cs  = dec_valid & (cpu_a[15:14] == 2'b11);            // $C000-$FFFF
    wire vera_cs    = dec_valid & (cpu_a[15:5]  == 11'b10011111001);  // $9F20-$9F3F
    wire ym_cs      = dec_valid & (cpu_a[15:4]  == 12'h9F4);          // $9F40-$9F4F
    wire via1_cs    = dec_valid & (cpu_a[15:4]  == 12'h9F0);          // $9F00-$9F0F
    wire via2_cs    = dec_valid & (cpu_a[15:4]  == 12'h9F1);          // $9F10-$9F1F
    wire serial0_cs = dec_valid & (cpu_a[15:3]  == 13'h13FC);         // $9FE0-$9FE7
    wire serial1_cs = dec_valid & (cpu_a[15:3]  == 13'h13FD);         // $9FE8-$9FEF
    wire hi_ram_cs  = dec_valid & (cpu_a[15:13] == 3'b101);           // $A000-$BFFF
    wire lowram_cs  = dec_valid & ~(cpu_a[15:14] == 2'b11)
                    & ~(cpu_a[15:8] == 8'h9F) & ~(cpu_a[15:13] == 3'b101); // $0000-$9EFF
    wire acc_9f3e   = cpu_bus_valid & (cpu_a == 16'h9F3E);
    wire acc_9f3f   = cpu_bus_valid & (cpu_a == 16'h9F3F);
    wire sdi_acc    = sd_img & (acc_9f3e | acc_9f3f);

    reg [7:0] rom_bank_r = 8'h00;
    reg [7:0] ram_bank_r = 8'h00;
    always @(posedge clk_sys or negedge cpu_reset_n) begin
        if (!cpu_reset_n) begin
            rom_bank_r <= 8'h00;
            ram_bank_r <= 8'h00;
        end else if (cpu_en) begin
            if (!cpu_vpb) rom_bank_r <= 8'h00;          // '816 vector pull -> KERNAL bank
            else if (lowram_cs && ~cpu_rwn) begin
                if (cpu_a == 16'h0001) rom_bank_r <= cpu_do;
                if (cpu_a == 16'h0000) ram_bank_r <= cpu_do;
            end
        end
    end

    wire vector_fetch = cpu02_sel ? (cpu_rwn & (cpu_a[15:3] == 13'b1111_1111_1111_1)
                                             & (cpu_a[2:0] != 3'b000) & (cpu_a[2:0] != 3'b001))
                                  : ~cpu_vpb;
    wire [7:0] eff_rom_bank = vector_fetch ? 8'h00 : rom_bank_r;
    wire rom_open_sel = (eff_rom_bank[7:4] == 4'h1);   // banks 16-31: no ROM, $FF

    // ========================================================================
    // Memory port
    // ========================================================================
    // the same decoding on the raw CPU outputs, for the request (taken at the end of phase 1)
    wire r_valid   = raw_bus_valid | ~raw_rwn;
    wire r_kernal  = r_valid & (raw_a[15:14] == 2'b11);
    wire r_hiram   = r_valid & (raw_a[15:13] == 3'b101);
    wire r_lowram  = r_valid & ~(raw_a[15:14] == 2'b11) & ~(raw_a[15:8] == 8'h9F) & ~(raw_a[15:13] == 3'b101);
    wire r_vector  = cpu02_sel ? (raw_rwn & (raw_a[15:3] == 13'b1111_1111_1111_1)
                                          & (raw_a[2:0] != 3'b000) & (raw_a[2:0] != 3'b001))
                               : ~raw_vpb;
    wire [7:0] r_bank = r_vector ? 8'h00 : rom_bank_r;
    wire mem_cs = r_lowram | r_hiram | (r_kernal & (r_bank[7:4] != 4'h1));
    wire mem_wr = ~raw_rwn & (r_lowram | r_hiram | (r_kernal & (|r_bank[7:5]) & (cart_all_ram | cart_bank_wr)));
    assign cart_bank = r_bank;
    always @(posedge clk_sys) begin
        mem_req <= 1'b0;
        if (phase == 4'd1) begin                 // every cycle (a repeated one asks again)
            mem_req   <= mem_cs & cpu_reset_n;
            mem_we    <= mem_wr;
            mem_wdata <= raw_do;
            mem_addr  <= r_kernal ? {3'b001, r_bank, raw_a[13:0]}           // 0x400000
                       : r_hiram  ? {4'b0000, ram_bank_r, raw_a[12:0]}      // 0x000000
                       :            {9'b010000000, raw_a};                  // 0x800000
        end
    end

    // ========================================================================
    // VERA: the bus as on the X16 (/RD /WR qualified by PHI2), held address / data
    // ========================================================================
    reg  [4:0] vera_rdaddr = 5'd0, vera_wraddr = 5'd0;
    reg  [7:0] vera_wrdata = 8'd0;
    reg        vera_rd_stb = 1'b0, vera_wr_stb = 1'b0;
    reg  [7:0] vera_rd_q = 8'd0;
    wire [7:0] vera_rddata;
    always @(posedge clk_sys) begin
        if (phase == 4'd4 && mem_ready && vera_cs) begin      // the strobe rises in phase 5
            if (cpu_rwn) begin
                vera_rdaddr <= cpu_a[4:0];
                vera_rd_stb <= 1'b1;
            end else begin
                vera_wraddr <= cpu_a[4:0];
                vera_wrdata <= cpu_do;
                vera_wr_stb <= 1'b1;
            end
        end
        if (cpu_ce) begin                                     // ... and falls with the cycle
            vera_rd_stb <= 1'b0;
            vera_wr_stb <= 1'b0;
        end
        if (phase == 4'd8) vera_rd_q <= vera_rddata;          // one sample of the read data
    end

    wire vera_lrck, vera_bck, vera_dat;
    wire vera_spi_sck, vera_spi_mosi, vera_spi_ssel_n;
    top u_vera (
        .clk25           (clk_vera),
        .extbus_cs_n     (~(vera_rd_stb | vera_wr_stb)),
        .extbus_rd_n     (~vera_rd_stb),
        .extbus_wr_n     (~vera_wr_stb),
        .extbus_rdaddr   (vera_rdaddr),
        .extbus_wraddr   (vera_wraddr),
        .extbus_wrdata   (vera_wrdata),
        .extbus_rddata   (vera_rddata),
        .extbus_irq_n    (vera_irq_n),
        .vga_r           (vga_r),
        .vga_g           (vga_g),
        .vga_b           (vga_b),
        .vga_hsync       (vga_hs),
        .vga_vsync       (vga_vs),
        .vga_de          (vga_de),
        .vram_addr       (vram_addr),
        .vram_wrdata     (vram_wrdata),
        .vram_wrnibblesel(vram_wrnibblesel),
        .vram_write      (vram_write),
        .vram_rddata_ext (vram_rddata),
        .vram_req        (vram_req),
        .vram_busy       (vram_busy),
        .spi_sck         (vera_spi_sck),
        .spi_mosi        (vera_spi_mosi),
        .spi_miso        (spi_miso),
        .spi_ssel_n_sd   (vera_spi_ssel_n),
        .audio_lrck      (vera_lrck),
        .audio_bck       (vera_bck),
        .audio_data      (vera_dat),
        .audio_left      (vera_audio_l),
        .audio_right     (vera_audio_r)
    );
    assign spi_sck  = vera_spi_sck;
    assign spi_mosi = vera_spi_mosi;
    assign spi_cs_n = vera_spi_ssel_n | sd_img;

    // ========================================================================
    // SD on an image: VERA's SPI registers $9F3E (data) / $9F3F (control) answered here
    // ($9F3F = {busy, 0000, autotx, slow, select}); the card model answers each byte at once.
    // ========================================================================
    reg sdi_autotx = 1'b0, sdi_slow = 1'b0;
    always @(posedge clk_sys or negedge cpu_reset_n) begin
        if (!cpu_reset_n) begin
            sdi_cs <= 1'b0; sdi_autotx <= 1'b0; sdi_slow <= 1'b0;
            sdi_tx_stb <= 1'b0; sdi_tx_data <= 8'hFF;
        end else begin
            sdi_tx_stb <= 1'b0;
            if (cpu_en && sdi_acc) begin
                if (~cpu_rwn) begin
                    if (acc_9f3f) begin
                        sdi_autotx <= cpu_do[2];
                        sdi_slow   <= cpu_do[1];
                        sdi_cs     <= cpu_do[0];
                    end else begin
                        sdi_tx_data <= cpu_do;
                        sdi_tx_stb  <= 1'b1;
                    end
                end else if (acc_9f3e && sdi_autotx) begin
                    sdi_tx_data <= 8'hFF;
                    sdi_tx_stb  <= 1'b1;
                end
            end
        end
    end
    wire [7:0] sdi_status = {1'b0, 4'b0000, sdi_autotx, sdi_slow, sdi_cs};

    // ========================================================================
    // YM2151 (IKAOPM): phiM 3.579545 MHz from an NCO on clk_sys; the bus FSM of x16.sv in one clock
    // ========================================================================
    reg [26:0] ym_nco = 27'd0;
    reg        ym_pcen_n = 1'b1;
    always @(posedge clk_sys) begin
        if (ym_nco >= 27'd96_000_000 - 27'd3_579_545) begin
            ym_nco    <= ym_nco + 27'd3_579_545 - 27'd96_000_000;
            ym_pcen_n <= 1'b0;
        end else begin
            ym_nco    <= ym_nco + 27'd3_579_545;
            ym_pcen_n <= 1'b1;
        end
    end

    reg        ym_bus_wr = 1'b0;
    reg        ym_a0_r   = 1'b0;
    reg  [7:0] ym_d_r    = 8'h00;
    reg  [7:0] ym_status = 8'h00;
    reg  [1:0] ym_post   = 2'd0;
    reg [11:0] ym_tmo    = 12'd0;
    wire [7:0] ym_od;
    wire       ym_pending = (ym_post != 2'd0);
    always @(posedge clk_sys or negedge cpu_reset_n) begin
        if (!cpu_reset_n) begin
            ym_post <= 2'd0; ym_bus_wr <= 1'b0;
        end else case (ym_post)
        2'd0: begin
            ym_status <= ym_od;                          // idle: continuous status read
            if (cpu_en && ym_cs && ~cpu_rwn) begin
                ym_a0_r   <= cpu_a[0];
                ym_d_r    <= cpu_do;
                ym_bus_wr <= 1'b1;
                ym_tmo    <= 12'd64;                     // ~670 ns > 2 phiM
                ym_post   <= 2'd1;
            end
        end
        2'd1: begin
            if (ym_tmo != 12'd0) ym_tmo <= ym_tmo - 12'd1;
            else begin
                ym_bus_wr <= 1'b0;
                if (ym_a0_r) begin                       // data write: follow the OPM busy flag
                    ym_post <= 2'd2;
                    ym_tmo  <= 12'd768;                  // ~8 us for the rise
                end else
                    ym_post <= 2'd0;
            end
        end
        2'd2: begin
            ym_tmo <= ym_tmo - 12'd1;
            if (ym_od[7]) begin
                ym_post <= 2'd3;
                ym_tmo  <= 12'd1920;                     // ~20 us >= the real busy time
            end else if (ym_tmo == 12'd0)
                ym_post <= 2'd0;
        end
        2'd3: begin
            ym_tmo <= ym_tmo - 12'd1;
            if (!ym_od[7] || ym_tmo == 12'd0) ym_post <= 2'd0;
        end
        endcase
    end
    wire [7:0] ym_rd_data = {ym_status[7] | ym_pending, ym_status[6:0]};

    wire [15:0] ym_emu_l, ym_emu_r;
    IKAOPM #(
        .FULLY_SYNCHRONOUS (1),
        .FAST_RESET        (1),
        .USE_BRAM          (0)
    ) u_ym2151 (
        .i_EMUCLK       (clk_sys),
        .i_phiM_PCEN_n  (ym_pcen_n),
        .i_IC_n         (cpu_reset_n),
        .i_CS_n         (1'b0),
        .i_RD_n         (ym_bus_wr),
        .i_WR_n         (~ym_bus_wr),
        .i_A0           (ym_bus_wr ? ym_a0_r : 1'b0),
        .i_D            (ym_d_r),
        .o_D            (ym_od),
        .o_D_OE         (),
        .o_CT1          (),
        .o_CT2          (),
        .o_IRQ_n        (ym_irq_n),
        .o_SH1          (),
        .o_SH2          (),
        .o_SO           (),
        .o_EMU_R        (ym_emu_r),
        .o_EMU_L        (ym_emu_l),
        .o_EMU_R_SAMPLE (),
        .o_EMU_L_SAMPLE ()
    );
    always @(posedge clk_sys) begin
        ym_audio_l <= ym_emu_l;
        ym_audio_r <= ym_emu_r;
    end

    // ========================================================================
    // VIA1: I2C (SMC, RTC), SNES pads; VIA2: user port (nothing)
    // ========================================================================
    wire [7:0] via1_data;
    wire [7:0] via1_pa_in, via1_pa_out, via1_pa_oe;
    wire [7:0] via1_pb_in, via1_pb_out, via1_pb_oe;
    wire smc_sda_drv_low, rtc_sda_drv_low;
    wire via_sda_drv_low = via1_pa_oe[0] & ~via1_pa_out[0];
    wire via_scl_drv_low = via1_pa_oe[1] & ~via1_pa_out[1];
    wire bus_sda = ~(via_sda_drv_low | smc_sda_drv_low | rtc_sda_drv_low);
    wire bus_scl = ~via_scl_drv_low;

    rtc_x16 #(.CLK_HZ(96_000_000)) u_rtc (
        .clk            (clk_sys),
        .reset_n        (cpu_reset_n),
        .sda_bus        (bus_sda),
        .scl_bus        (bus_scl),
        .sda_drive_low  (rtc_sda_drv_low),
        .hps_rtc        (rtc),
        .nv_we          (nv_we),
        .nv_addr        (nv_addr),
        .nv_wdata       (nv_wdata),
        .nv_snoop_we    (nv_snoop_we),
        .nv_snoop_addr  (nv_snoop_addr),
        .nv_snoop_data  (nv_snoop_data),
        .nv_dirty_toggle(nv_dirty_toggle)
    );

    wire snes_latch = via1_pa_out[2] | ~via1_pa_oe[2];
    wire snes_clk   = via1_pa_out[3] | ~via1_pa_oe[3];
    wire snes_data1, snes_data2;
    snes_pad u_pad1 (.clk(clk_sys), .reset_n(cpu_reset_n), .joy(joy1), .latch(snes_latch), .jclk(snes_clk), .data(snes_data1));
    snes_pad u_pad2 (.clk(clk_sys), .reset_n(cpu_reset_n), .joy(joy2), .latch(snes_latch), .jclk(snes_clk), .data(snes_data2));

    assign via1_pa_in[0]   = bus_sda;
    assign via1_pa_in[1]   = bus_scl;
    assign via1_pa_in[3:2] = via1_pa_out[3:2] | ~via1_pa_oe[3:2];
    assign via1_pa_in[4]   = 1'b1;          // pad 4 absent
    assign via1_pa_in[5]   = 1'b1;          // pad 3 absent
    assign via1_pa_in[6]   = snes_data2;
    assign via1_pa_in[7]   = snes_data1;
    assign via1_pb_in[7:6] = 2'b11;         // IEC: nothing
    assign via1_pb_in[5:0] = via1_pb_out[5:0] | ~via1_pb_oe[5:0];

    via65c22 u_via1 (
        .clk     (clk_sys),
        .reset_n (cpu_reset_n),
        .cs      (via1_cs & commit),
        .rwn     (cpu_rwn),
        .enable  (cpu_en),
        .ce      (cpu_ce),
        .addr    (cpu_a[3:0]),
        .di      (cpu_do),
        .do_o    (via1_data),
        .pa_in   (via1_pa_in),
        .pa_out  (via1_pa_out),
        .pa_oe   (via1_pa_oe),
        .pb_in   (via1_pb_in),
        .pb_out  (via1_pb_out),
        .pb_oe   (via1_pb_oe),
        .ca1_in  (1'b0),
        .ca2_in  (1'b0),
        .cb1_in  (1'b0),
        .cb2_in  (1'b0),
        .irq_n   (via1_irq_n)
    );

    wire [7:0] via2_data;
    wire [7:0] via2_pa_out, via2_pa_oe, via2_pb_out, via2_pb_oe;
    via65c22 u_via2 (
        .clk     (clk_sys),
        .reset_n (cpu_reset_n),
        .cs      (via2_cs & commit),
        .rwn     (cpu_rwn),
        .enable  (cpu_en),
        .ce      (cpu_ce),
        .addr    (cpu_a[3:0]),
        .di      (cpu_do),
        .do_o    (via2_data),
        .pa_in   (via2_pa_out | ~via2_pa_oe),
        .pa_out  (via2_pa_out),
        .pa_oe   (via2_pa_oe),
        .pb_in   (via2_pb_out | ~via2_pb_oe),
        .pb_out  (via2_pb_out),
        .pb_oe   (via2_pb_oe),
        .ca1_in  (1'b0),
        .ca2_in  (1'b0),
        .cb1_in  (1'b0),
        .cb2_in  (1'b0),
        .irq_n   (via2_irq_n)
    );

    // ========================================================================
    // Serial card: two 16550 ($9FE0 14.7456 MHz crystal, $9FE8 for MIDI: 16 MHz crystal)
    // ========================================================================
    wire [7:0] serial0_data, serial1_data;
    x16_serial_card #(.CLK_HZ(96_000_000), .DEFAULT_DIVISOR(16'd8), .TICK_K(6826667)) u_serial0 (
        .clk(clk_sys), .reset_n(cpu_reset_n), .cs(serial0_cs), .rwn(cpu_rwn), .enable(cpu_en),
        .addr(cpu_a[2:0]), .di(cpu_do), .do_o(serial0_data),
        .uart_rxd(uart0_rxd), .uart_cts(uart0_cts), .uart_dsr(1'b0), .uart_ri(1'b0),
        .uart_txd(uart0_txd), .uart_rts(uart0_rts), .uart_dtr());
    x16_serial_card #(.CLK_HZ(96_000_000), .DEFAULT_DIVISOR(16'd32), .TICK_K(6291456)) u_serial1 (
        .clk(clk_sys), .reset_n(cpu_reset_n), .cs(serial1_cs), .rwn(cpu_rwn), .enable(cpu_en),
        .addr(cpu_a[2:0]), .di(cpu_do), .do_o(serial1_data),
        .uart_rxd(uart1_rxd), .uart_cts(uart1_cts), .uart_dsr(1'b0), .uart_ri(1'b0),
        .uart_txd(uart1_txd), .uart_rts(uart1_rts), .uart_dtr());

    // ========================================================================
    // SMC: PS/2 keyboard and mouse over I2C ($42), reset / NMI requests
    // ========================================================================
    wire [7:0] smc_uart_byte;
    wire       smc_uart_byte_valid;
    ps2_to_smc_bridge #(.TPM_DELAY(48_000_000), .TPM_RATE(8_832_000)) u_ps2_bridge (
        .clk             (clk_sys),
        .reset_n         (cpu_reset_n),
        .ps2_key         (ps2_key),
        .ps2_mouse       (ps2_mouse),
        .ps2_mouse_wheel (ps2_wheel),
        .uart_byte       (smc_uart_byte),
        .uart_byte_valid (smc_uart_byte_valid)
    );
    smc_x16 u_smc (
        .clk                (clk_sys),
        .reset_n            (cpu_reset_n),
        .sda_bus            (bus_sda),
        .scl_bus            (bus_scl),
        .sda_drive_low      (smc_sda_drv_low),
        .uart_byte          (smc_uart_byte),
        .uart_byte_valid    (smc_uart_byte_valid),
        .power_off_req      (smc_power_off_req),
        .reset_req          (smc_reset_req),
        .nmi_req            (smc_nmi_req),
        .act_led_r          (act_led),
        .dbg_kbd_count      (),
        .dbg_saw_start      (),
        .dbg_saw_addr_match (),
        .dbg_saw_byte       (),
        .dbg_saw_repeat     (),
        .dbg_saw_stop       (),
        .dbg_saw_tx         (),
        .dbg_last_cmd       (),
        .dbg_last_addr_byte (),
        .dbg_kbd_pop        (),
        .dbg_tx_byte        ()
    );

    // ========================================================================
    // CPU data in
    // ========================================================================
    reg [7:0] open_bus_r = 8'h00;
    always @(posedge clk_sys)
        if (cpu_en) open_bus_r <= cpu_rwn ? cpu_di : cpu_do;

    assign cpu_di = kernal_cs ? (rom_open_sel ? 8'hFF : mem_rdata) :
                    hi_ram_cs ? mem_rdata    :
                    (sdi_acc & acc_9f3e) ? sdi_rx_data :
                    (sdi_acc & acc_9f3f) ? sdi_status  :
                    vera_cs   ? vera_rd_q    :
                    ym_cs     ? ym_rd_data   :
                    via1_cs   ? via1_data    :
                    via2_cs   ? via2_data    :
                    serial0_cs ? serial0_data :
                    serial1_cs ? serial1_data :
                    lowram_cs ? mem_rdata    :
                                open_bus_r;

endmodule

`default_nettype wire
