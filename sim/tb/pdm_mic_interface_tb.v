`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/31/2026 12:08:48 PM
// Design Name: 
// Module Name: pdm_mic_interface_tb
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


module pdm_mic_interface_tb(

    );
    
    reg clk_global;
    reg mic_data;
    wire clk_mic;
    wire pdm_bit;
    
    initial begin
        clk_global = 0;
    end
    
    always #5 clk_global = ~clk_global;
    
    always@(negedge clk_mic) begin
        #30;
        mic_data = $random;
    end
    
    pdm_mic_interface dut(
        .clk_global(clk_global),
        .mic_data(mic_data),
        .clk_mic(clk_mic),
        .pdm_bit(pdm_bit)
        );
    
endmodule
