`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/26/2026 03:36:04 PM
// Design Name: 
// Module Name: pdm_mic_interface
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


module pdm_mic_interface(
    input clk_global,
    input mic_data,
    output pdm_bit,
    output clk_mic
    );
    
    mic_clock_generator gen_inst(
        .clk_global(clk_global),
        .clk_mic(clk_mic)
        );
        
    pdm_capture cap_inst(
        .clk_mic(clk_mic),
        .mic_data(mic_data),
        .pdm_bit(pdm_bit)
        );
    
 
endmodule
