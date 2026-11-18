`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/09/2026 05:41:53 PM
// Design Name: 
// Module Name: fir_sample_buffer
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


module fir_sample_buffer(
    input clk,
    input reset,
    input sample_valid,
    input signed [17:0] sample_in,
    input [7:0] address,
    output reg signed [17:0] sample_out    
    );
    parameter NUM_TAPS = 151;
    
    reg [7:0] valid_samples = 0;
    reg signed [17:0] samples [0: NUM_TAPS - 1];
    reg [7:0] write_point = 0;
    always @(posedge clk or negedge reset) begin
        if (~reset) begin
            write_point <= 0;
            valid_samples <= 0;
        end
        else if (sample_valid) begin
            samples[write_point] <= sample_in;
    
            if (write_point == NUM_TAPS - 1)
                write_point <= 0;
            else
                write_point <= write_point + 1'b1;
    
            if (valid_samples < NUM_TAPS)
                valid_samples <= valid_samples + 1'b1;
        end
    end
     
    wire [7:0] read_index;
    assign read_index = (write_point > address) ?
                         (write_point - address - 1'b1) :
                         (write_point + NUM_TAPS - 1'b1 - address);
                         
    always @(posedge clk or negedge reset) begin
       if (~reset) begin
           sample_out <= 0;
       end
       else begin
           if (address < valid_samples)
               sample_out <= samples[read_index];
           else
               sample_out <= 0;
       end
    end
        
endmodule
