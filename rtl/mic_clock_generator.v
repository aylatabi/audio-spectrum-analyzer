`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/31/2026 09:56:21 AM
// Design Name: 
// Module Name: mic_clock_generator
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


module mic_clock_generator(
    input clk_global,
    output reg clk_mic = 0 // 2.4 MHz
    );
    
    wire clk_24MHz, clk_lock;
    
    clk_wiz_0 intermediate_mic (
        .clk_in1 (clk_global),
        .clk_out1 (clk_24MHz),
        .locked (clk_lock) );
     
     // Sync lock signal   
     reg sync1 = 0;
     reg sync2 = 0;
     always@(posedge clk_24MHz) begin
        sync1 <= clk_lock;
        sync2 <= sync1;
     end
     
     // Counter behavior
     reg[2:0] counter;
     always@(posedge clk_24MHz) begin
        if (~sync2) begin
            counter <= 0;
        end
        else if (counter == 3'd4) begin
            counter <= 0;
        end
        else
            counter <= counter + 1'b1;
        end

    // Clk divider behavior
    always@(posedge clk_24MHz) begin
        if (~sync2) begin
            clk_mic <= 0;
        end
        else if (counter == 3'd4) begin
            clk_mic <= ~clk_mic;
        end
        else
            clk_mic <= clk_mic;
        end
         
endmodule
