// sim only: a 65C02 that does nothing (the model of the 65C816 alone builds and runs faster)
module mj65c02_wrap (input wire clk, input wire enable, input wire res_n, input wire irq_n, input wire nmi_n,
    input wire rdy, output wire r_w_n, output wire sync, output wire [15:0] addr, input wire [7:0] din,
    output wire [7:0] dout, output wire [15:0] pc, output wire bus_valid);
    assign r_w_n = 1'b1; assign sync = 1'b0; assign addr = 16'd0; assign dout = 8'd0; assign pc = 16'd0; assign bus_valid = 1'b0;
endmodule
