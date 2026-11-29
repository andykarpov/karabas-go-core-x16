`timescale 1ns / 1ps
`default_nettype none

// karabas: the input of kg_mcu2 in the MiSTer hps_io formats that ps2_to_smc_bridge (vinej) takes.
//   keyboard: the PS/2 set 2 bytes (PS2_KIND 0) -> ps2_key {toggle, pressed, extended, code}; the
//             Pause sequence (E1 14 77 E1 F0 14 F0 77) = one make of extended 77 (the bridge sends
//             its break itself, as for hps_io)
//   mouse:    MS_X / MS_Y (signed deltas, Y down) / MS_Z (wheel) / MS_B -> ps2_mouse {toggle, dy (up),
//             dx, status} + ps2_wheel
//   pads:     JOY_L / JOY_R ([1] up [2] down [3] left [4] right [5] start [6] A [7] B [8] C [9] X
//             [10] Y [11] Z [12] mode) -> the MiSTer joystick bits of snes_pad (0 right 1 left 2 down
//             3 up, 4 A 5 B 6 X 7 Y 8 L 9 R 10 Select 11 Start): C = L, Z = R, mode = Select
// All in clk (clk_bus); the words change at once (the machine reads them in the related clk_sys).

module x16_hid (
    input  wire        clk,
    input  wire  [7:0] ps2_code,
    input  wire        ps2_kind,
    input  wire        ps2_wr,
    input  wire  [7:0] ms_x,
    input  wire  [7:0] ms_y,
    input  wire  [7:0] ms_z,
    input  wire  [7:0] ms_b,
    input  wire        ms_wr,
    input  wire [15:0] joy_l,
    input  wire [15:0] joy_r,
    output reg  [10:0] ps2_key = 11'd0,
    output reg  [24:0] ps2_mouse = 25'd0,
    output reg   [7:0] ps2_wheel = 8'd0,
    output wire [11:0] joy1,
    output wire [11:0] joy2
);

reg e0 = 1'b0, f0 = 1'b0;
reg [2:0] skip = 3'd0;            // the rest of the Pause sequence
always @(posedge clk) begin
    if (ps2_wr && !ps2_kind) begin
        if (skip != 3'd0)
            skip <= skip - 3'd1;
        else if (ps2_code == 8'hE1) begin
            skip <= 3'd7;
            ps2_key <= {~ps2_key[10], 1'b1, 1'b1, 8'h77};
        end else if (ps2_code == 8'hE0)
            e0 <= 1'b1;
        else if (ps2_code == 8'hF0)
            f0 <= 1'b1;
        else begin
            ps2_key <= {~ps2_key[10], ~f0, e0, ps2_code};
            e0 <= 1'b0;
            f0 <= 1'b0;
        end
    end
end

wire [7:0] dy = 8'd0 - ms_y;      // PS/2: up is positive
always @(posedge clk)
    if (ms_wr) begin
        ps2_mouse <= {~ps2_mouse[24], dy, ms_x, 1'b0, 1'b0, dy[7], ms_x[7], 1'b1, ms_b[2], ms_b[1], ms_b[0]};
        ps2_wheel <= ms_z;
    end
// the status byte: {y overflow, x overflow, y sign, x sign, 1, middle, right, left}
function [11:0] pad;
    input [15:0] j;
    pad = {j[5], j[12], j[11], j[8], j[10], j[9], j[7], j[6], j[1], j[2], j[3], j[4]};
endfunction
assign joy1 = pad(joy_l);
assign joy2 = pad(joy_r);

endmodule

`default_nettype wire
