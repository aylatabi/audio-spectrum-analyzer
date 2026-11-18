`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/31/2026 01:09:54 PM
// Design Name: 
// Module Name: cic_integrate_tb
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


module cic_integrate_tb(

    );
    
    reg pdm_bit;
    reg clk_mic;
    wire signed [17:0] integrate_out;
    
    cic_integrate dut(
        .clk_mic(clk_mic),
        .pdm_bit(pdm_bit),
        .integrate_out(integrate_out)
        );
    
    
    initial begin
        clk_mic = 0;
    end
    
    always #208.333 clk_mic = ~clk_mic;
    
    initial begin
        pdm_bit = 1'b1;
        repeat(10) @(negedge clk_mic);
        
        pdm_bit = 0;
        repeat(10) @(negedge clk_mic);
        
        dut.integrate1 = 18'sd131070;
        pdm_bit = 1;
        repeat(3) @(negedge clk_mic);
        
        dut.integrate1 = -18'sd131071;
        pdm_bit = 0;
        repeat(3) @(negedge clk_mic);
        
        $finish;
    end    
    
endmodule
