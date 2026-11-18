# Sam microphone -> PCM handoff (REQUIRED before claiming end-to-end integration)

The uploaded Sam snapshot includes `mic_clock_generator.v`, `pdm_capture.v`, `cic_integrate.v`, `cic_decimate.v`, and `cic_comb.v`. `cic.v` currently has an empty body. `clk_wiz_0` is referenced but not supplied. There is no finished, resettable, validated 48 kHz signed PCM module with a 100 MHz `pcm_valid` pulse in the uploaded code. Do not pretend this is complete.

## Exact handoff contract

- All processing on same Nexys A7-100T. 100 MHz board clock.
- Microphone pins: J5 = M_CLK (FPGA to mic), H5 = M_DATA (mic to FPGA), F5 = M_LRSEL (FPGA to mic). Sam should configure L/R select to match capture edge.
- Sam supplies a module with `clk_100mhz`, reset, microphone data input, microphone clock output, `pcm_sample[15:0]` (signed two's-complement), `pcm_valid` synchronous to 100 MHz for exactly one cycle per sample. If the filter runs in 2.4 MHz clock domain, add a documented asynchronous FIFO or safely synchronized transfer into 100 MHz.
- Output cadence: 48,000 samples/s nominal. No unannounced truncation or clipping. Record CIC gain normalization and FIR frequency response; the 3rd-order CIC output cannot be treated as finished audio by name alone.
- Tell Fritz actual module name, port names, `clk_wiz_0` config, reset timing, and testbench.

## Wiring into working tone top

1. Copy `rtl/integration/nexys_fft_vga_top.sv` into `nexys_fft_vga_mic_top.sv` and rename the top module.
2. Remove the `pcm_sine_axi_source u_tone` block. Instantiate Sam's finished PCM provider and connect `pcm_valid`/`pcm_sample` to `fft_live_pipeline`. DO NOT replace the FFT or VGA parts.
3. Add all Sam RTL and actual clock IP to Vivado's sources, and ensure clocks/resets are constrained.
4. Add microphone pins J5/H5/F5 to a *new* verified XDC matching Sam's top-level mic ports; do not use those pins for other functions.
5. Run a PCM-count test, then the FFT tone test with a function generator/synthetic mic input if available, then live speech and silence tests.
6. Record buffer drops and FFT output sequence gaps separately.

The current `BUILD_NEXYS_TONE.cmd` intentionally does not instantiate Sam's incomplete microphone chain.
