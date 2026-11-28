//`default_nettype none
// karabas: generic multiplier-accumulator (DSP48A1 by inference) in place of the Lattice pmi_dsp,
// taken from vinej/X16_Mister 3a22474 vera/fpga/source/mult_accum.v (same behaviour: TOP/BOT output
// select 00 = adder output unregistered, accumulator held unless accumulate, load = {B, A}).
module mult_accum (
    input  wire        clk,

    input  wire [15:0] input_a_16,
    input  wire [15:0] input_b_16,
    input  wire        mult_enabled,
    input  wire        reset_accum,
    input  wire        accumulate,
    input  wire        add_or_sub,

    output wire [31:0] output_32);

    // Power-up at 0 like the SB_MAC16 output FFs (Quartus honors the
    // initializer; without it ModelSim propagates X until the first
    // accumulator reset and poisons every multiply result).
    reg [31:0] accum_r = 32'd0;

    wire signed [31:0] mult_result = $signed(input_a_16) * $signed(input_b_16);

    wire [31:0] adder_out = add_or_sub ? (accum_r - mult_result)
                                       : (accum_r + mult_result);

    // OLOAD equivalent: multiplier disabled passes the raw cache through.
    wire [31:0] adder_or_load = mult_enabled ? adder_out
                                             : {input_b_16, input_a_16};

    always @(posedge clk) begin
        if (reset_accum) begin
            accum_r <= 32'd0;
        end else if (accumulate) begin
            accum_r <= adder_or_load;
        end
    end

    assign output_32 = adder_or_load;

endmodule
