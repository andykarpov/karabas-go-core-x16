`timescale 1ns / 1ps
// x16_cart_ld: a raw image, a typed .crt with bank 32, one without it (its magic must be zeroed),
// eject. The SDRAM port: a write takes 12 clocks (one CPU cycle). A cart space of 3.5 MB is too
// much for a quick test: CART_BYTES = banks 32..39 (128 KB).
// iverilog -g2012 -o tb tb_cart_ld.v ../rtl/karabas/x16_cart_ld.v && vvp tb
module tb;
reg clk = 0;
always #5 clk = ~clk;

reg active = 0, eject = 0, wr = 0;
reg [22:0] off = 0;
reg [7:0] data = 0;
wire ready, busy, s_wr;
wire [24:0] s_addr;
wire [7:0] s_data;
reg [7:0] rd_bank = 0;
wire rd_wr;
reg [255:0] wmask;
task getmask;
    integer j;
    begin
        for (j = 0; j < 256; j = j + 1) begin rd_bank = j; #1 wmask[j] = rd_wr; end
    end
endtask
reg s_busy = 0;
reg [3:0] s_cnt = 0;

x16_cart_ld #(.CART_BYTES(22'h20000)) dut (.clk(clk), .active(active), .eject(eject), .wr(wr), .off(off), .data(data),
    .ready(ready), .busy(busy), .s_wr(s_wr), .s_addr(s_addr), .s_data(s_data), .s_busy(s_busy), .rd_bank(rd_bank), .rd_wr(rd_wr));

reg [7:0] mem [0:131071];      // banks 32..39
integer wipes = 0, errors = 0, outside = 0;
always @(posedge clk) begin
    if (s_wr) begin
        if (s_busy) begin $display("ERROR: write while busy"); errors = errors + 1; end
        s_busy <= 1; s_cnt <= 11;
        if (s_addr[24:22] != 3'b001 || s_addr[21:14] < 8'd32) begin
            $display("ERROR: write at %h", s_addr); errors = errors + 1;
        end
        if (s_addr[21:14] < 8'd40) mem[{s_addr[16:14] , s_addr[13:0]}] <= s_data; else outside = outside + 1;
        if (s_data == 8'h00) wipes = wipes + 1;
    end else if (s_busy) begin
        if (s_cnt == 0) s_busy <= 0; else s_cnt <= s_cnt - 1;
    end
end

reg [7:0] file [0:200000];
integer flen;

task send_file;
    integer i;
    begin
        @(posedge clk) active <= 1;
        for (i = 0; i < flen; i = i + 1) begin
            if (i % 512 == 0) begin
                @(posedge clk);
                while (!ready) @(posedge clk);
            end
            @(posedge clk) begin wr <= 1; off <= i; data <= file[i]; end
            @(posedge clk) wr <= 0;
            repeat (22) @(posedge clk);       // a byte every 250 ns (24 clocks of 96 MHz)
        end
        @(posedge clk) active <= 0;
        @(posedge clk);
        while (busy) @(posedge clk);
    end
endtask

task check(input [16:0] a, input [7:0] v, input [8*24-1:0] what);
    if (mem[a] !== v) begin
        $display("ERROR %0s: mem[%h] = %h, want %h", what, a, mem[a], v); errors = errors + 1;
    end
endtask

function [7:0] magic(input integer i);
    reg [8*16-1:0] m;
    begin
        m = {"CX16 CARTRIDGE", 8'h0D, 8'h0A};
        magic = m[8*(15-i) +: 8];
    end
endfunction

integer i, b;
initial begin
    for (i = 0; i < 131072; i = i + 1) mem[i] = 8'hAA;

    // ---- raw: 20000 bytes, byte i = i * 7
    flen = 20000;
    for (i = 0; i < flen; i = i + 1) file[i] = (i * 7) & 8'hFF;
    wipes = 0;
    send_file;
    if (wipes < 32'h20000) begin $display("ERROR: wipe wrote %0d zeros", wipes); errors = errors + 1; end
    for (i = 0; i < flen; i = i + 1) check(i, (i * 7) & 8'hFF, "raw");
    check(20000, 0, "raw end");
    getmask;
    if (wmask != 0) begin $display("ERROR: raw wmask %h", wmask); errors = errors + 1; end
    $display("raw done, %0d zero writes", wipes);

    // ---- typed with bank 32 (ROM) and bank 34 (RAM, data), bank 35 RAM without data
    for (i = 0; i < 480; i = i + 1) file[i] = 0;
    for (i = 0; i < 16; i = i + 1) file[i] = magic(i);
    file[256 + 0] = 1;     // bank 32: ROM with data
    file[256 + 2] = 3;     // bank 34: RAM with data (INIT_RAM)
    file[256 + 3] = 2;     // bank 35: RAM, no data
    flen = 480 + 2 * 16384;
    for (i = 0; i < 16384; i = i + 1) begin file[480 + i] = 8'h11 + i[7:0]; file[480 + 16384 + i] = 8'h55 ^ i[7:0]; end
    send_file;
    for (i = 0; i < 16384; i = i + 1) begin
        check(i, 8'h11 + i[7:0], "typed b32");
        check(32768 + i, 8'h55 ^ i[7:0], "typed b34");
        check(16384 + i, 0, "typed b33");
    end
    getmask;
    if (wmask != (256'd3 << 34)) begin $display("ERROR: typed wmask %h", wmask); errors = errors + 1; end
    $display("typed done");

    // ---- typed without bank 32: its first 16 bytes (the magic written as raw) must be 0
    for (i = 0; i < 480; i = i + 1) file[i] = 0;
    for (i = 0; i < 16; i = i + 1) file[i] = magic(i);
    file[256 + 1] = 1;     // bank 33 only
    flen = 480 + 16384;
    for (i = 0; i < 16384; i = i + 1) file[480 + i] = 8'h77;
    send_file;
    for (i = 0; i < 16; i = i + 1) check(i, 0, "no b32 magic");
    for (i = 0; i < 16384; i = i + 1) check(16384 + i, 8'h77, "typed b33");
    getmask;
    if (wmask != 0) begin $display("ERROR: wmask %h", wmask); errors = errors + 1; end
    $display("typed without bank 32 done");

    // ---- eject
    @(posedge clk) eject <= 1;
    @(posedge clk) eject <= 0;
    @(posedge clk);
    while (busy) @(posedge clk);
    for (i = 0; i < 131072; i = i + 1) check(i, 0, "eject");
    $display("eject done");

    if (errors == 0) $display("PASS"); else $display("FAIL: %0d errors", errors);
    $finish;
end
endmodule
