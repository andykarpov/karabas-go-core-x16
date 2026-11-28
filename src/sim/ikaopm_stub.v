// sim only: a YM2151 that does nothing (status 0, no IRQ): the model runs much faster without IKAOPM
module IKAOPM #(parameter FULLY_SYNCHRONOUS = 1, parameter FAST_RESET = 0, parameter USE_BRAM = 0) (
    input wire i_EMUCLK, input wire i_phiM_PCEN_n, input wire i_IC_n, input wire i_CS_n, input wire i_RD_n,
    input wire i_WR_n, input wire i_A0, input wire [7:0] i_D, output wire [7:0] o_D, output wire o_D_OE,
    output wire o_CT1, output wire o_CT2, output wire o_IRQ_n, output wire o_SH1, output wire o_SH2,
    output wire o_SO, output wire [15:0] o_EMU_R, output wire [15:0] o_EMU_L,
    output wire o_EMU_R_SAMPLE, output wire o_EMU_L_SAMPLE);
    assign o_D = 8'd0; assign o_D_OE = 1'b0; assign o_CT1 = 1'b0; assign o_CT2 = 1'b0; assign o_IRQ_n = 1'b1;
    assign o_SH1 = 1'b0; assign o_SH2 = 1'b0; assign o_SO = 1'b0; assign o_EMU_R = 16'd0; assign o_EMU_L = 16'd0;
    assign o_EMU_R_SAMPLE = 1'b0; assign o_EMU_L_SAMPLE = 1'b0;
endmodule
