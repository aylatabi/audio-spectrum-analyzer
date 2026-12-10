// spectrum_processor.v
// Reads one FFT frame from the buffer, turns it into 32 bar heights (VGA spec).
//
//   bin k (Re, Im) -> power = Re^2 + Im^2
//                  -> bin 0 (DC) forced to 0
//                  -> each bar = max power over 8 bins (512-pt: bins 0..255, bar j = 8j..8j+7)
//                  -> height   = 8*log2(power), 0..255  (proportional to dB)
//
// Bar heights are stored inside; the VGA side reads them with bar_rd_idx.
`timescale 1ns / 1ps

module spectrum_processor (
    input  wire        clk,
    input  wire        rst,

    // FFT output buffer (mock now, real one later)
    input  wire        frame_ready,
    output reg         frame_ack,
    output reg  [10:0] rd_addr,
    input  wire signed [15:0] rd_re,
    input  wire signed [15:0] rd_im,

    // results
    input  wire [4:0]  bar_rd_idx,          // which bar to read (0..31)
    output wire [7:0]  bar_rd_height,       // its height (0..255)
    output reg  [10:0] peak_bin,            // loudest bin of the last frame
    output reg         frame_done           // 1-cycle pulse: new bars are ready
);
    localparam LAST_BIN = 11'd255;          // 32 bars x 8 bins (512-pt FFT, bins 0..255)

    // ------------------------------------------------------------
    // 8*log2(p): position of the highest 1 bit, plus the next 3 bits
    // ------------------------------------------------------------
    function [7:0] log_height;
        input [31:0] p;
        integer i;
        reg [4:0] n;
        reg [2:0] frac;
        begin
            n = 0;
            for (i = 0; i < 32; i = i + 1)
                if (p[i]) n = i;
            if (n >= 3) frac = p >> (n - 3);
            else        frac = p << (3 - n);
            log_height = (p == 0) ? 8'd0 : {n, frac};   // {n,frac} = 8*n + frac
        end
    endfunction

    // ------------------------------------------------------------
    // Bar storage (32 x 8 bits)
    // ------------------------------------------------------------
    reg [7:0] bars [0:31];
    assign bar_rd_height = bars[bar_rd_idx];

    integer b;
    initial for (b = 0; b < 32; b = b + 1) bars[b] = 0;

    // ------------------------------------------------------------
    // Pipeline, one bin per clock:
    //   stage 0: send rd_addr
    //   stage 1: buffer returns Re, Im (1-cycle BRAM latency)
    //   stage 2: power registered
    //   stage 3: bar finished -> log -> write height
    // ------------------------------------------------------------
    localparam S_IDLE = 2'd0, S_SCAN = 2'd1, S_ACK = 2'd2, S_WAITLOW = 2'd3;
    reg [1:0] state;
    reg       issuing;                      // still sending addresses

    reg [10:0] addr1;  reg v1;              // stage 1 tags
    reg [10:0] addr2;  reg v2;              // stage 2 tags
    reg [31:0] power2;

    reg [31:0] grp_max;                     // running max inside the current bar
    reg [31:0] best_power;
    reg [10:0] best_bin;

    reg [31:0] bar_val3;  reg [4:0] bar_idx3;  reg v3;   // stage 3

    wire signed [31:0] re2 = rd_re * rd_re;
    wire signed [31:0] im2 = rd_im * rd_im;

    // max of this group including the bin in stage 2
    wire [31:0] grp_next = (addr2[2:0] == 3'd0) ? power2 :
                           (power2 > grp_max ? power2 : grp_max);

    always @(posedge clk) begin
        if (rst) begin
            state      <= S_IDLE;
            issuing    <= 0;
            rd_addr    <= 0;
            v1 <= 0; v2 <= 0; v3 <= 0;
            frame_ack  <= 0;
            frame_done <= 0;
            peak_bin   <= 0;
            best_power <= 0;
            best_bin   <= 0;
            grp_max    <= 0;
        end else begin
            frame_ack  <= 0;
            frame_done <= 0;

            // ---- stage 1: data for addr1 is on rd_re / rd_im ----
            addr1 <= rd_addr;
            v1    <= issuing;

            // ---- stage 2: register power ----
            addr2  <= addr1;
            v2     <= v1;
            // bin 0 is DC (mic / CIC offset): drop it so bar 0 reflects bins 1..7
            power2 <= (addr1 == 11'd0) ? 32'd0 : re2 + im2;

            // ---- group max, peak, and finished bars ----
            v3 <= 0;
            if (v2) begin
                grp_max <= grp_next;
                if (power2 > best_power) begin
                    best_power <= power2;
                    best_bin   <= addr2;
                end
                if (addr2[2:0] == 3'd7) begin          // last bin of this bar (8 bins)
                    bar_val3 <= grp_next;
                    bar_idx3 <= addr2[7:3];
                    v3       <= 1;
                end
            end

            // ---- stage 3: log + store ----
            if (v3) bars[bar_idx3] <= log_height(bar_val3);

            // ---- control ----
            case (state)
                S_IDLE: if (frame_ready) begin
                    rd_addr    <= 0;
                    issuing    <= 1;
                    best_power <= 0;
                    best_bin   <= 0;
                    state      <= S_SCAN;
                end

                S_SCAN: begin
                    if (issuing) begin
                        if (rd_addr == LAST_BIN) issuing <= 0;
                        else                     rd_addr <= rd_addr + 1;
                    end
                    // done when the last bar has been written
                    if (v3 && bar_idx3 == 5'd31) state <= S_ACK;
                end

                S_ACK: begin
                    peak_bin   <= best_bin;
                    frame_ack  <= 1;
                    frame_done <= 1;
                    state      <= S_WAITLOW;
                end

                S_WAITLOW: if (!frame_ready) state <= S_IDLE;
            endcase
        end
    end
endmodule
