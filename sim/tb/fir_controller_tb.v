`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/11/2026 02:06:41 PM
// Design Name: 
// Module Name: fir_controller_tb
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


module fir_controller_tb(

    );
    reg clk = 0;
    reg reset;
    reg empty;
    wire [7:0] address;
    wire rd_en, calc_en, mac_clear, fir_valid;
    
    fir_controller dut(
        .clk(clk),
        .reset(reset),
        .empty(empty),
        .address(address),
        .rd_en(rd_en),
        .calc_en(calc_en),
        .mac_clear(mac_clear),
        .fir_valid(fir_valid)
        );
        
    always #5 clk = ~clk;
    
    initial begin
        reset = 0;
        empty = 1'b1;
        #10;
        reset = 1'b1;
        repeat (3) @(posedge clk);
        empty = 0;
        #200;
        $finish;
    end
        
        
    
endmodule
