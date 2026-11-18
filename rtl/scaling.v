`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/14/2026 05:10:24 PM
// Design Name: 
// Module Name: scaling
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


module scaling(
    input fir_out_valid,
    input signed [41:0] fir_out,
    output signed [15:0] fft_sample,
    output fft_ready
    );
    
    wire signed [41:0] rounded_result;
    assign rounded_result = (fir_out + 42'sd32768) >>> 16;
    
    assign fft_sample =
    (rounded_result > 42'sd32767)  ? 16'sd32767 :
    (rounded_result < -42'sd32768) ? -16'sd32768 :
                                     rounded_result[15:0];
    
    assign fft_ready = fir_out_valid;         
                
    
    
endmodule
