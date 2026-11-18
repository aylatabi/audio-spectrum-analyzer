`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/11/2026 02:53:12 PM
// Design Name: 
// Module Name: fir_sample_buffer_tb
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


module fir_sample_buffer_tb(

    );
    reg clk = 0;
    reg reset;
    reg sample_valid;
    reg signed [17:0] sample_in;
    reg [7:0] address;
    wire signed [17:0] sample_out;
    
    always #5 clk = ~clk;
    
    fir_sample_buffer dut(
        .clk(clk),
        .reset(reset),
        .sample_valid(sample_valid),
        .sample_in(sample_in),
        .address(address),
        .sample_out(sample_out)
        );
    integer i, j;  
    initial begin
        reset = 0;
        sample_valid = 0;
        #20;
        sample_valid = 1;
        reset = 1;
        sample_in = 18'b000000000000000001;
        for (i = 0; i < 5; i = i + 1) begin
            @(negedge clk);
            address = i;
            @(posedge clk);
            #2;
        end
        repeat (5) @(posedge clk);
        sample_in = 0;
        reset = 0;
        #20;
        reset = 1;
        address = 0;
        sample_in = 18'b000000000000000001;
        
        for (i = 0; i < 7; i = i + 1) begin
        // Write one new sample
            @(negedge clk);
            sample_valid = 1;
            sample_in = i + 1;
        
            @(negedge clk);
            sample_valid = 0;
        end
    
        // Read all 5 taps
        for (j = 0; j < 5; j = j + 1) begin
            @(negedge clk);
            address = j;
            @(posedge clk);
            #2;
        end       
        $finish;      
    end
    
endmodule
