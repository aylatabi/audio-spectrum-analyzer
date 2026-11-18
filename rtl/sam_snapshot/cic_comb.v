`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/31/2026 01:47:28 PM
// Design Name: 
// Module Name: cic_comb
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


module cic_comb(
    input clk_mic,
    input decimate_valid,
    input signed [17:0] comb_in,
    output reg signed [15:0] comb_out = 0,
    output reg comb_valid = 0
    );
    
    reg signed [17:0] comb1 = 0;
    reg signed [17:0] comb1_prev = 0;
    reg signed [17:0] comb2 = 0;
    reg signed [17:0] comb2_prev = 0;
    reg signed [17:0] comb_out_prev = 0;
    reg[2:0] valid_pipeline = 0;
    always@(posedge clk_mic) begin
        if (decimate_valid) begin
            comb1 <= comb_in - comb1_prev;
            comb1_prev <= comb_in;
            comb2 <= comb1 - comb2_prev;
            comb2_prev <= comb1;
            comb_out <= comb2 - comb_out_prev;
            comb_out_prev <= comb2;
            
            valid_pipeline <= {valid_pipeline[1:0], 1'b1};
        end
        
        comb_valid <= decimate_valid && valid_pipeline;
   end
    
endmodule
