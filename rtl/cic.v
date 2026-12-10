`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/31/2026 12:20:58 PM
// Design Name: 
// Module Name: cic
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


module cic(
    input pdm_bit,
    input clk_mic,
    input reset,
    output[17:0] cic_out,
    output cic_valid
    );
    
    wire [17:0] integrate_out;
    cic_integrate integrate_inst(
        .pdm_bit(pdm_bit),
        .clk_mic(clk_mic),
        .reset(reset),
        .integrate_out(integrate_out)
        );
    
    wire decimate_valid;
    wire [17:0] decimate_out;
    cic_decimate decimate_inst(
        .clk_mic(clk_mic),
        .reset(reset),
        .decimate_in(integrate_out),
        .decimate_out(decimate_out),
        .decimate_valid(decimate_valid)
        );
        
    cic_comb comb_inst(
        .clk_mic(clk_mic),
        .reset(reset),
        .decimate_valid(decimate_valid),
        .comb_in(decimate_out),
        .comb_out(cic_out),
        .comb_valid(cic_valid)
        );
    
    
endmodule
