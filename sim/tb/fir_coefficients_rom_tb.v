`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/11/2026 02:38:13 PM
// Design Name: 
// Module Name: fir_coefficients_rom_tb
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


module fir_coefficient_rom_tb(

    );
    reg clk = 0;
    reg [7:0] address;
    wire [15:0] coefficient;
    
    always #5 clk = ~clk;
    
    fir_coefficient_rom dut(
        .clk(clk),
        .address(address),
        .coefficient(coefficient)
        );
    
    integer i;
    initial begin
        address = 0;
        for (i = 0; i < 151; i = i + 1) begin
            @(negedge clk);
            address = i;
            @(posedge clk);
            #1;
        end
        
        $finish;
    end
    
    
    
endmodule
