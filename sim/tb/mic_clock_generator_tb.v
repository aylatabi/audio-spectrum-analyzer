`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/31/2026 10:14:27 AM
// Design Name: 
// Module Name: mic_clock_generator_tb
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


module mic_clock_generator_tb(

    );
    
    reg clk_global;
    wire clk_mic;
    
    mic_clock_generator dut(
        .clk_global(clk_global),
        .clk_mic(clk_mic)
        );
    
    initial begin
        clk_global = 0;
    end
    
    always #5 clk_global = ~clk_global;
    
    
    
endmodule
