`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/31/2026 12:45:06 PM
// Design Name: 
// Module Name: cic_decimate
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


module cic_decimate(
    input clk_mic,
    input reset,
    input signed [17:0] decimate_in,
    output reg signed [17:0] decimate_out,
    output reg decimate_valid = 0
    );
    
    parameter DECIMATION_FACTOR = 50;
    
    reg[5:0] counter = 0;
    always@(posedge clk_mic or negedge reset) begin
        if (!reset) begin
            decimate_out <= 0;
            counter <= 0;
            decimate_valid <= 0;
        end
        else begin
            if (counter == DECIMATION_FACTOR - 1'b1) begin
                decimate_out <= decimate_in;
                decimate_valid <= 1'b1;
                counter <= 0;
            end
            else begin
                counter <= counter + 1'b1;
                decimate_valid <= 1'b0;
            end
        end
    end
  
endmodule
