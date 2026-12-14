module ssfm_pll(
    input  wire refclk,
    input  wire reset,
    output wire clk_vdp,
    output wire locked
);

altera_pll #(
    .fractional_vco_multiplier("false"),
    .reference_clock_frequency("50.0 MHz"),
    .operation_mode("direct"),
    .number_of_clocks(1),
    .output_clock_frequency0("21.477273 MHz"),
    .phase_shift0("0 ps"),
    .duty_cycle0(50),
    .pll_type("General"),
    .pll_subtype("General")
) pll_inst (
    .refclk(refclk),
    .rst(reset),
    .outclk(clk_vdp),
    .locked(locked),
    .fbclk(1'b0),
    .fboutclk()
);
endmodule
