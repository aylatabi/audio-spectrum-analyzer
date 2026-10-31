`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/31/2026 11:10:52 AM
// Design Name: 
// Module Name: pdm_capture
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

// Make LRSEL high --> mic begins to make data available on negedge of clk
// Data is captured on the following posedge
module pdm_capture(
    input clk_mic,
    input mic_data,
    output reg pdm_bit 
    );

    always@(posedge clk_mic) begin
            pdm_bit <= mic_data;
    end
    
    
endmodule
