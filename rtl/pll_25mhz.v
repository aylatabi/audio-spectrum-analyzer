// 100 MHz in -> 25 MHz pixel clock (PLLE2, same role as Clocking Wizard).
// VCO = 100 * 8 = 800 MHz; CLKOUT0 = 800 / 32 = 25 MHz.
`timescale 1ns / 1ps

module pll_25mhz (
    input  wire clk_100mhz,
    output wire clk_25mhz,
    output wire locked
);

    wire clkfb;
    wire clkout0_raw;

    PLLE2_BASE #(
        .BANDWIDTH      ("OPTIMIZED"),
        .CLKFBOUT_MULT  (8),
        .CLKIN1_PERIOD  (10.0),
        .CLKOUT0_DIVIDE (32),
        .CLKOUT0_PHASE  (0.0),
        .DIVCLK_DIVIDE  (1),
        .STARTUP_WAIT   ("FALSE")
    ) u_pll (
        .CLKIN1   (clk_100mhz),
        .CLKFBIN  (clkfb),
        .CLKFBOUT (clkfb),
        .CLKOUT0  (clkout0_raw),
        .RST      (1'b0),
        .PWRDWN   (1'b0),
        .LOCKED   (locked)
    );

    BUFG u_bufg (.I(clkout0_raw), .O(clk_25mhz));

endmodule
