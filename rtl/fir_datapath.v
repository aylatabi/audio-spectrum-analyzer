`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/11/2026 03:47:55 PM
// Design Name: 
// Module Name: fir_datapath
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


module fir_datapath(
    input clk, reset,
    input fir_valid,
    input mac_clear,
    input calc_en,
    input signed [17:0] sample,
    input signed [15:0] coefficient,
    output reg signed [41:0] fir_out,
    output reg fir_out_valid
    );

    wire signed [33:0] mult_result;
    reg signed [41:0] mac;

    assign mult_result = coefficient * sample;

    always @(posedge clk or negedge reset) begin
        if (~reset) begin
            fir_out <= 0;
            mac <= 0;
            fir_out_valid <= 0;
        end
        else begin
            fir_out_valid <= 0;

            if (mac_clear) begin
                mac <= 0;
            end
            else if (calc_en) begin
                mac <= mac + mult_result;
            end

            if (fir_valid) begin
                fir_out <= mac;
                fir_out_valid <= 1;
            end
        end
    end

endmodule
