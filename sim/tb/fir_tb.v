`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/13/2026 09:31:51 PM
// Design Name: 
// Module Name: fir_tb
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

module fir_tb();

    reg clk = 0;
    reg reset;
    reg empty;
    reg signed [17:0] sample_in;

    wire signed [41:0] fir_out;
    wire fir_out_valid;

    always #5 clk = ~clk;

    fir dut(
        .clk(clk),
        .reset(reset),
        .empty(empty),
        .sample_in(sample_in),
        .fir_out(fir_out),
        .fir_out_valid(fir_out_valid)
    );

    integer i;

    initial begin
        reset = 0;
        empty = 1;
        sample_in = 0;

        repeat (5) @(negedge clk);
        reset = 1;

        // Send 151 samples, all equal to 1
        for (i = 0; i < 151; i = i + 1) begin

            @(negedge clk);
            sample_in = 1;
            empty = 0;

            // Wait for sample request
            @(posedge dut.rd_en);

            // Allow buffer to capture sample
            @(negedge clk);
            empty = 1;

            // Wait for completed FIR calculation
            @(posedge fir_out_valid);
            @(negedge clk);
        end

        repeat (10) @(negedge clk);
        $finish;
    end

endmodule
