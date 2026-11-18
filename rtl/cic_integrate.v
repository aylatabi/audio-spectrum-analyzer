`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/31/2026 12:26:35 PM
// Design Name: 
// Module Name: cic_integrate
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


module cic_integrate(
    input pdm_bit,
    input clk_mic,
    input reset,
    output reg signed [17:0] integrate_out = 0
    );
    
    reg signed [17:0] integrate1;
    reg signed [17:0] integrate2;
    always@(posedge clk_mic or negedge reset) begin
        if (!reset) begin
            integrate1 <= 0;
            integrate2 <= 0;
            integrate_out <= 0;
        end
        else begin
            integrate2 <= integrate2 + integrate1;
            integrate_out <= integrate_out + integrate2;
            if (pdm_bit == 1'b1) begin
                integrate1 <= integrate1 + 1'b1;
            end
            else begin
                integrate1 <= integrate1 - 1'b1;
            end
        end
    end
    
endmodule
