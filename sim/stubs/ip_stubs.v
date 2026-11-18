// ip_stubs.v -- behavioral stand-ins for Vivado IP, for iverilog/xsim only.
// Do NOT add to synthesis: the build script generates the real IP.
`timescale 1ns / 1ps

// clk_wiz_0: 100 MHz in -> 24 MHz out, locked after 1 us
module clk_wiz_0 (input clk_in1, output reg clk_out1 = 0, output reg locked = 0);
    initial #1000 locked = 1;
    always #20.8333 clk_out1 = ~clk_out1;   // 24.0 MHz
endmodule

// fifo_generator_0: independent clocks, first-word-fall-through, 18 x 16
module fifo_generator_0 (
    input rst, input wr_clk, input rd_clk,
    input [17:0] din, input wr_en, input rd_en,
    output [17:0] dout, output full, output overflow,
    output empty, output underflow
);
    reg [17:0] mem [0:15];
    reg [4:0] wp = 0, rp = 0;
    reg ovf = 0, unf = 0;
    assign dout      = mem[rp[3:0]];
    assign empty     = (wp == rp);
    assign full      = (wp - rp) == 5'd16;
    assign overflow  = ovf;
    assign underflow = unf;
    always @(posedge wr_clk or posedge rst)
        if (rst) begin wp <= 0; ovf <= 0; end
        else begin
            ovf <= wr_en && full;
            if (wr_en && !full) begin mem[wp[3:0]] <= din; wp <= wp + 1; end
        end
    always @(posedge rd_clk or posedge rst)
        if (rst) begin rp <= 0; unf <= 0; end
        else begin
            unf <= rd_en && empty;
            if (rd_en && !empty) rp <= rp + 1;
        end
endmodule
