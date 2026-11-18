`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/09/2026 05:31:21 PM
// Design Name: 
// Module Name: fir_coefficient_rom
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


module fir_coefficient_rom(
    input clk,
    input [7:0] address,
    output reg signed [15:0] coefficient
    );
    parameter NUM_TAPS = 151;
    
    reg signed [15:0] coefficients [0: NUM_TAPS - 1];
    
    initial begin
        $readmemh("fir_coefficients.mem", coefficients);
    end
    
    always@(posedge clk) begin
        coefficient <= coefficients[address];
    end
    
    
endmodule
