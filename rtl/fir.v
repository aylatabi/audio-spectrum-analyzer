`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/13/2026 09:10:18 PM
// Design Name: 
// Module Name: fir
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


module fir(
    input clk,
    input reset,
    input empty,
    input signed [17:0] sample_in,
    output signed [41:0] fir_out,
    output fir_out_valid,
    output rd_en                // pops the CIC->FIR FIFO (one pulse per sample)
    );

    wire [7:0] address;
    wire calc_en, mac_clear, fir_valid;
    fir_controller control(
        .clk(clk),
        .reset(reset),
        .empty(empty),
        .address(address),
        .rd_en(rd_en),
        .calc_en(calc_en),
        .mac_clear(mac_clear),
        .fir_valid(fir_valid)
        );
    
    wire signed [17:0] sample_buffer_out;     
    fir_sample_buffer sample_buff(
        .clk(clk),
        .reset(reset),
        .sample_valid(rd_en),
        .sample_in(sample_in),
        .address(address),
        .sample_out(sample_buffer_out)
        );
    
    wire signed [15:0] coefficient;
    fir_coefficient_rom coef_rom(
        .clk(clk),
        .address(address),
        .coefficient(coefficient)
        );
        
     fir_datapath datapath(
        .clk(clk),
        .reset(reset),
        .mac_clear(mac_clear),
        .calc_en(calc_en),
        .fir_valid(fir_valid),
        .sample(sample_buffer_out),
        .coefficient(coefficient),
        .fir_out(fir_out),
        .fir_out_valid(fir_out_valid)
        );
        
endmodule
