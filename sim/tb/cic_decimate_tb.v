`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/31/2026 01:26:53 PM
// Design Name: 
// Module Name: cic_decimate_tb
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module cic_decimate_tb(

    );
    reg clk_mic = 0;
    reg signed [17:0] decimate_in = 0;
    wire signed [17:0] decimate_out;
    wire decimate_valid;

    cic_decimate #(
        .DECIMATION_FACTOR(50)
    ) dut (
        .clk_mic(clk_mic),
        .decimate_in(decimate_in),
        .decimate_out(decimate_out),
        .decimate_valid(decimate_valid)
    );

    // 2.4 MHz clock
    always #208.333 clk_mic = ~clk_mic;

    // Change input every clock cycle
    always @(negedge clk_mic) begin
        decimate_in <= decimate_in + 1'b1;
    end

    initial begin
        #100000;  // Simulate for 100 us
        $finish;
    end
endmodule
