`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/06/2026 09:44:45 PM
// Design Name: 
// Module Name: cic_tb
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


module cic_tb(

    );
    reg pdm_bit;
    reg clk_mic;
    reg reset;
    wire signed [17:0] cic_out;
    wire cic_valid;
    
    cic dut(
        .pdm_bit(pdm_bit),
        .clk_mic(clk_mic),
        .reset(reset),
        .cic_out(cic_out),
        .cic_valid(cic_valid)
        );
    
    initial begin
        clk_mic = 0;
    end
    always #208.333 clk_mic = ~clk_mic;
    
    initial begin
        reset = 1;
        pdm_bit = 1;
        #400;
        reset = 0;
        #16.667;
        reset = 1;
        
        // Test constant high input
        #200000;
        
        reset = 0;
        #200;
        reset = 1;
        pdm_bit = 0;
        
        // Test constant low input
        #200000;
        $finish;
   end  
        
        
    
    
    
    
endmodule
