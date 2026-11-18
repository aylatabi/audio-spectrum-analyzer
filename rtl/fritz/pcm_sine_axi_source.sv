// Optional next stage: synthesizable PCM FFT-input generator, no microphone.
// Send this module's AXI4-Stream to xfft_00.s_axis_data_* instead of Sam's PDM.
// PCM ROM contains 512 samples of half-scale 937.5Hz SIN @ 48kHz.
// XFFT's input is assumed {Im[15:0]=0, Re[15:0]=signed PCM}.
// Add tones/pcm_937hz_512.mem to Vivado project as a Memory Initialization File.
// Requires FFT IP configured for 512 samples, 16-bit real+imag input.
module pcm_sine_axi_source #(
    parameter integer CLOCK_HZ = 100_000_000,
    parameter integer SAMPLE_HZ = 48_000
) (
    input wire clk,
    input wire reset,
    input wire tready,
    output reg tvalid,
    output reg [31:0] tdata,
    output reg tlast,
    output reg [31:0] lost_samples
);
    reg signed [15:0] rom [0:511];
    initial $readmemh("pcm_937hz_512.mem", rom);
    reg [8:0] sample_addr;
    reg [31:0] phase_accumulator;
    reg sample_tick;
    // Avoid clock division rounding: 48,000 ticks/s on average.
    always @(posedge clk) begin
        if (reset) begin
            phase_accumulator <= 0;
            sample_tick <= 0;
        end else if (phase_accumulator >= CLOCK_HZ - SAMPLE_HZ) begin
            phase_accumulator <= phase_accumulator + SAMPLE_HZ - CLOCK_HZ;
            sample_tick <= 1;
        end else begin
            phase_accumulator <= phase_accumulator + SAMPLE_HZ;
            sample_tick <= 0;
        end
    end
    always @(posedge clk) begin
        if (reset) begin
            sample_addr <= 0;
            tvalid <= 0;
            tdata <= 0;
            tlast <= 0;
            lost_samples <= 0;
        end else begin
            if (tvalid && tready) tvalid <= 0;
            if (sample_tick) begin
                if (!tvalid || tready) begin
                    tvalid <= 1;
                    tdata <= {16'd0, rom[sample_addr]};
                    tlast <= (sample_addr == 9'd511);
                    sample_addr <= sample_addr + 1'b1;
                end else lost_samples <= lost_samples + 1'b1;
            end
        end
    end
endmodule
