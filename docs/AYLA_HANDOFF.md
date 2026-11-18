# Ayla VGA handoff (real FFT instead of mock)

Ayla's uploaded `vga_top.v` currently instantiates `fft_buffer_mock`, so its original VGA test cannot prove microphone-FFT integration. Her actual `spectrum_processor`, `vga_timing`, `vga_bars`, and `pll_25mhz` are preserved unchanged in `rtl/ayla/`.

The new `fft_vga_frame_buffer` consumes the full 512-bin natural-order XFFT output, retains bins 0..255, and presents a stable frame with single-clock-latency 32-bit BRAM-like reads to Ayla's `spectrum_processor`. It responds to `frame_ack` and retains two banks to decouple FFT output from scanning. UART packet output is independent.

Run `TEST_FFT_TO_AYLA.cmd` to simulate a known complex bin at k=10 through the real frame buffer and Ayla spectrum_processor. Expected `TEST_PASS` with peak=10 and nonzero bar 1. Verify 640x480 VGA on board after a clean Nexys Vivado build.

Ayla should review normalization, bar gain, colors and CDC. The original 32-bar mapping uses linear groups of 8 bins, with frequencies 93.75 Hz per bin. No Python visualization code appeared in her upload.
