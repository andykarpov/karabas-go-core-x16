`timescale 1ns / 1ps
`default_nettype none

// karabas: the clock of the firmware (kg_mcu2 RTC registers, rtc_mode 3 = MSM6242B: registers 0-12 one
// BCD digit each, S1 S10 MI1 MI10 H1 H10 D1 D10 MO1 MO10 Y1 Y10 W; the mcu writes them every 500 ms)
// -> the MiSTer RTC word of rtc_x16 {toggle, weekday 0-6, year, month, date, hour, min, sec} (BCD).
// The toggle flips when the time changed. Setting the clock from the X16 is not passed back (backlog).

module x16_rtc (
    input  wire        clk,
    output reg   [7:0] rtc_a = 8'd0,  // to kg_mcu2, the data a clock later
    input  wire  [7:0] rtc_do,
    output reg  [64:0] rtc = 65'd0
);

reg [7:0] a_d = 8'd0;
reg [51:0] digits = 52'd0;
reg [51:0] last = 52'd0;
always @(posedge clk) begin
    rtc_a <= (rtc_a == 8'd12) ? 8'd0 : rtc_a + 8'd1;
    a_d <= rtc_a;
    digits[a_d[3:0] * 4 +: 4] <= rtc_do[3:0];
    if (a_d == 8'd12) begin               // a whole pass: publish it when it changed
        last <= digits;
        if (digits != last)
            rtc <= {~rtc[64], 8'd0,
                    {5'd0, digits[50:48]},                 // weekday
                    digits[47:44], digits[43:40],          // Y10 Y1
                    digits[39:36], digits[35:32],          // MO10 MO1
                    digits[31:28], digits[27:24],          // D10 D1
                    digits[23:20], digits[19:16],          // H10 H1
                    digits[15:12], digits[11:8],           // MI10 MI1
                    digits[7:4], digits[3:0]};             // S10 S1
    end
end

endmodule

`default_nettype wire
