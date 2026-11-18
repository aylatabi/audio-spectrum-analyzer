`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/10/2026 10:41:14 AM
// Design Name: 
// Module Name: cic_fir_fifo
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


module cic_fir_fifo(
    input clk_mic,
    input clk_100MHz,
    input reset,
    input signed [17:0] cic_out,
    input cic_valid,
    input rd_en,
    output signed [17:0] sample_out,
    output full,
    output empty,
    output overflow,
    output underflow
    );
    
    wire wr_en;
    assign wr_en = cic_valid && !full;
    
    fifo_generator_0 inst (
        .rst(~reset),              // input wire rst
        .wr_clk(clk_mic),        // input wire wr_clk
        .rd_clk(clk_100MHz),        // input wire rd_clk
        .din(cic_out),              // input wire [17 : 0] din
        .wr_en(wr_en),          // input wire wr_en
        .rd_en(rd_en),          // input wire rd_en
        .dout(sample_out),            // output wire [17 : 0] dout
        .full(full),            // output wire full
        .overflow(overflow),    // output wire overflow
        .empty(empty),          // output wire empty
        .underflow(underflow)  // output wire underflow
        );
        
endmodule
