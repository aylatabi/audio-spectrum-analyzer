`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/13/2026 08:55:43 PM
// Design Name: 
// Module Name: fir_datapath_tb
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


module fir_datapath_tb(

    );

    reg clk = 0;
    reg reset;
    reg fir_valid;
    reg mac_clear;
    reg calc_en;
    reg signed [17:0] sample;
    reg signed [15:0] coefficient;

    wire signed [41:0] fir_out;
    wire fir_out_valid;

    always #5 clk = ~clk;

    fir_datapath dut(
        .clk(clk),
        .reset(reset),
        .fir_valid(fir_valid),
        .mac_clear(mac_clear),
        .calc_en(calc_en),
        .sample(sample),
        .coefficient(coefficient),
        .fir_out(fir_out),
        .fir_out_valid(fir_out_valid)
    );

    integer i;

    initial begin
        reset = 0;
        fir_valid = 0;
        mac_clear = 0;
        calc_en = 0;
        sample = 0;
        coefficient = 0;

        #20;
        reset = 1;

        @(negedge clk);
        mac_clear = 1;

        @(negedge clk);
        mac_clear = 0;
        calc_en = 1;

        for (i = 0; i < 5; i = i + 1) begin
            sample = i + 1;
            coefficient = 2;

            @(negedge clk);
        end

        calc_en = 0;
        fir_valid = 1;

        @(negedge clk);
        fir_valid = 0;

        repeat (3) @(posedge clk);

        @(negedge clk);
        mac_clear = 1;

        @(negedge clk);
        mac_clear = 0;
        calc_en = 1;

        for (i = 0; i < 5; i = i + 1) begin
            sample = i + 1;
            coefficient = -1;

            @(negedge clk);
        end

        calc_en = 0;
        fir_valid = 1;

        @(negedge clk);
        fir_valid = 0;

        repeat (5) @(posedge clk);

        $finish;
    end

endmodule