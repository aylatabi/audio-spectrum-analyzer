`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/10/2026 10:37:50 AM
// Design Name: 
// Module Name: fir_controller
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


module fir_controller(
    input clk,
    input reset,
    input empty,
    output reg [7:0] address,
    output reg rd_en,
    output reg calc_en,
    output reg mac_clear,
    output reg fir_valid
    );
    parameter NUM_TAPS = 151;
    
    reg [1:0] state = 0;
    
    reg [7:0] count = 0;
    always@(posedge clk or negedge reset) begin
        if (~reset) begin
            address <= 0;
            count <= 0;
        end
        else begin
            if (state == 2'b10) begin
                if (count == NUM_TAPS - 1) begin
                    count <= count +1'b1;
                    address <= 0;
                end
                else if (count == NUM_TAPS) begin
                    count <= 0;
                    address <= 0;
                end
                else begin
                    address <= address + 1'b1;
                    count <= count +1'b1;
                end
            end
        end
    end
    
    
    
    
    
    always@(posedge clk or negedge reset) begin
        if (~reset) begin
            rd_en <= 0;
            calc_en <= 0;
            state <= 0;
            fir_valid <= 0;
            mac_clear <= 0;
        end
        else begin
            fir_valid <= 0;
            mac_clear <= 0;
            case (state)
            2'b00: begin
                if (~empty) begin
                    rd_en <= 1'b1; // goes to cic/fir buffer + fir sample buffer
                    state <= state + 1'b1;
                end
            end
            2'b01: begin
                state <= state + 1'b1;
                rd_en <= 0;
                mac_clear <= 1'b1;
            end
            2'b10: begin
                if (count == NUM_TAPS) begin
                    state <= state + 1'b1;
                end
                else if (address == 1'b0) begin
                    calc_en <= 1'b1;
                end
            end   
            2'b11: begin
                fir_valid <= 1'b1;
                calc_en <= 0;
                state <= 0;
            end
            endcase
        end
     end
    
endmodule
