`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/31/2026 11:39:18 AM
// Design Name: 
// Module Name: pdm_capture_tb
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


module pdm_capture_tb(

    );
    
    reg clk_mic = 0;
    reg mic_data;
    wire pdm_bit;
    
    always #208 clk_mic = ~clk_mic;
    
    pdm_capture dut(
        .clk_mic(clk_mic),
        .mic_data(mic_data),
        .pdm_bit(pdm_bit)
        );
    
    always@(negedge clk_mic) begin
        #30;
        mic_data = $random;
    end
    
    
    
endmodule
