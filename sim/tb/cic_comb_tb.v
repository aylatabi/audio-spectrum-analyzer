`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/06/2026 06:28:19 PM
// Design Name: 
// Module Name: cic_comb_tb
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


module cic_comb_tb(

    );
    reg clk_mic = 0;
    reg decimate_valid;
    reg signed [17:0] comb_in;
    wire signed [17:0] comb_out;
    wire comb_valid;
    
    cic_comb dut(
        .clk_mic(clk_mic),
        .decimate_valid(decimate_valid),
        .comb_in(comb_in),
        .comb_out(comb_out),
        .comb_valid(comb_valid)
        );
    
    parameter CLK_MIC_PERIOD = 208.333;
    always #CLK_MIC_PERIOD clk_mic = ~clk_mic;
    
    initial begin
        decimate_valid = 0;
        comb_in = 10;
        repeat(5) begin
            repeat(49) @(negedge clk_mic);
                decimate_valid = 1;
                comb_in = comb_in + 10;
            @(negedge clk_mic)
                decimate_valid = 0;
        end
        
        decimate_valid = 0;
        comb_in = -10;
        repeat(5) begin
            repeat(49) @(negedge clk_mic);
                decimate_valid = 1;
                comb_in = comb_in - 10;
            @(negedge clk_mic)
                decimate_valid = 0;
        end
    end

    
endmodule
