# VGA + mock spectrum on Nexys A7 (32 bars)

## Files

| File | Role |
|------|------|
| `sim/mocks/fft_buffer_mock.v` | Fake FFT buffer (`frames.mem`) |
| `rtl/spectrum_processor.v` | Bins → 32 bar heights |
| `rtl/pll_25mhz.v` | 100 MHz → 25 MHz pixel clock |
| `rtl/vga_timing.v` | 640×480 sync + pixel coordinates |
| `rtl/vga_bars.v` | Draws 32 bars from live heights |
| `board_test/vga_top.v` | Top: mock + spectrum + VGA |
| `board_test/frames.mem` | BRAM init for mock (from `scripts/gen_frames.py`) |
| `board_test/nexys_a7_vga.xdc` | Pin constraints |

## Vivado (2024.x)

1. Part `xc7a100tcsg324-1` (Nexys A7-100T).
2. **Add sources:** all Verilog files above — enable **mock** and **spectrum** (not disabled).
3. **Add** `board_test/frames.mem` as a source (memory init); keep `MEM_FILE` path or copy `frames.mem` into the run dir Vivado uses for `$readmemh` if init is empty after synth.
4. **Constraints:** `board_test/nexys_a7_vga.xdc`.
5. **Top module:** `vga_top`.
6. Synthesis → Implementation → Generate Bitstream → program device.

Expected: 32 bars cycling through **3 mock frames** (~20 ms per frame): silence, tone near bar **1**, tone near bar **4**. Regenerate data: `python scripts/gen_frames.py`, copy `frames.mem` to `board_test/` and rebuild.
