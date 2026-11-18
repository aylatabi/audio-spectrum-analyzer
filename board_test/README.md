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

Expected: 32 bars cycling through **24 mock frames** (~0.15 s per frame on board): ~22 animated partials plus a sweeping peak. Regenerate: `python scripts/gen_frames.py` (writes `frames.mem` to `board_test/`, `sim/mocks/`, etc.). Set `NFRAMES` in `vga_top` and testbenches to **24**.

---

# Full system: `system_top` (real FFT path)

`board_test/vga_top.v` above is the frozen backup demo. `rtl/system_top.v` is the
integration top: FFT output stream → `fft_stream_buffer` → `spectrum_processor` → VGA.

| File | Role |
|------|------|
| `rtl/fft_stream_buffer.v` | FFT AXI-Stream → ping-pong BRAM + `frame_ready`/`frame_ack` (replaces the mock buffer) |
| `rtl/spectrum_display.v` | Stream buffer + spectrum + CDC + smoothing + VGA |
| `rtl/system_top.v` | Top: PLL, FFT source (`USE_MOCK`), display, status LEDs |
| `sim/mocks/fft_stream_mock.v` | Replays `frames.mem` as an FFT output stream |
| `board_test/system_top.xdc` | VGA + LED pins (mic pins commented) |

## Interface the FFT must provide (100 MHz, `clk_100mhz`)

| Signal | Meaning |
|--------|---------|
| `fft_tdata[15:0]` | Re, signed 16-bit (scaled FFT output) |
| `fft_tdata[31:16]` | Im, signed 16-bit |
| `fft_tvalid` | bin valid |
| `fft_tlast` | last of the 512 bins in a frame |
| `fft_tuser[8:0]` | bin index (XK_INDEX) — only used when `USE_INDEX = 1` |
| `fft_tready` | always 1 (the buffer never stalls the FFT) |

Natural-order output → `USE_INDEX = 0`. Bit-reversed output (xfft default) → `USE_INDEX = 1` and drive `tuser`.

## Bring-up

1. Build with `USE_MOCK = 1`: should look identical to the backup demo. LD0 blinks, LD1/LD2 off.
2. Wire the FFT into the `g_fft` slot in `system_top.v`, set `USE_MOCK = 0`.
3. LD0 not blinking → no `tlast` arriving. LD1 on → frames aren't 512 bins. LD2 on → frames dropped.

## Sim

From `sim/mocks/` (needs `frames.mem`, `expected_*.mem` there):

```
iverilog -g2005 -o tb.vvp ../tb/tb_fft_stream_buffer.v ../../rtl/fft_stream_buffer.v fft_stream_mock.v ../../rtl/spectrum_processor.v && vvp tb.vvp
```

Variants: `-Ptb_fft_stream_buffer.WAIT=0` (back-to-back), `GAPS=1` (tvalid gaps), `BITREV=1` (bit-reversed + tuser).
