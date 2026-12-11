# EC551 Final Project: Live Audio Spectrum Analyzer on FPGA

**Board:** Digilent Nexys A7-100T (`xc7a100tcsg324-1`) · **Tools:** Vivado 2024.1 / 2025.1, Icarus Verilog, Python 3
**Team:** Sam Kochis · Fritz Illner · Ayla Tabi

The onboard PDM microphone is sampled, filtered down to 48 kHz PCM, run through a
512-point FFT, and shown as 32 frequency bars (0–24 kHz) on a 640×480 VGA monitor.
Everything runs in the FPGA fabric: no soft processor, no PC in the loop.
A switch swaps the microphone for a built-in 937.5 Hz test tone, so the FFT and
display can be checked without any sound source.

---

## Demo Video

**Link:** [https://drive.google.com/file/d/1Hm3QykYA6tbbX1LB0xPEGNl1dsgy5ueF/view?usp=sharing](https://drive.google.com/file/d/1Hm3QykYA6tbbX1LB0xPEGNl1dsgy5ueF/view?usp=sharing)

**Title:** Live Audio Spectrum Analyzer | EC551 Final Project

**Group Members:** Sam Kochis, Fritz Illner, Ayla Tabi

**Description:** We developed a real-time audio frequency visualizer on the Nexys A7-100T FPGA. The system captures audio from a PDM microphone and implements filtering and a 512-point FFT in hardware to visualize the frequency content of incoming audio. The demonstration provides an overview of the system architecture, hardware implementation, and real-time functionality.


## 1. Architecture

### Block diagram

```
   Nexys onboard PDM mic                       -- clk_mic (2.4 MHz) --
        │ 1-bit PDM
        ▼
   pdm_mic_interface  (mic clock: 24 MHz ÷ 10)
        ▼
   CIC decimator  (3rd order, ÷50)  → 48 kHz, 18-bit
        ▼
   async FIFO                                  -- clk_100mhz --
        ▼
   151-tap FIR → scaling → 16-bit PCM          pcm_sine_axi_source (937.5 Hz tone)
        │                                              │
        └──────────────► SW0 select ◄──────────────────┘
                              ▼
                   pcm_frame_buffer  (512 samples)
                              ▼  AXI-Stream
                   Xilinx XFFT  (512-pt, scaled 1/512)
                              ▼
                   fft_vga_frame_buffer  (2 banks, bins 0..255)
                              ▼
                   spectrum_processor
                   Re²+Im² → max of 8 bins → 8·log2 → 32 heights
                              ▼                -- clk_25mhz (pixel) --
                   vga_bars + vga_labels + vga_timing ──► VGA monitor
```

### Stages

| # | Stage | What it does | Module(s) |
|---|-------|--------------|-----------|
| 1 | Mic clock | `clk_wiz_0` makes 24 MHz, divided by 10 to the 2.4 MHz PDM clock | `mic_clock_generator.v` |
| 2 | PDM capture | Samples the 1-bit mic stream on the mic clock; `M_LRSEL` picks the edge | `pdm_mic_interface.v`, `pdm_capture.v` |
| 3 | CIC decimator | 3rd-order CIC (integrate → decimate ÷50 → comb): 2.4 MHz → 48 kHz, 18-bit | `cic.v`, `cic_integrate.v`, `cic_decimate.v`, `cic_comb.v` |
| 4 | Clock crossing | Async FIFO (`fifo_generator_0`) moves samples from `clk_mic` to 100 MHz | `cic_fir_fifo.v` |
| 5 | FIR | 151-tap FIR to fix CIC droop and low-pass before the FFT; coefficients in ROM | `fir.v`, `fir_controller.v`, `fir_datapath.v`, `fir_sample_buffer.v`, `fir_coefficient_rom.v` |
| 6 | Scaling | FIR output → 16-bit signed PCM | `scaling.v` |
| 7 | Mic wrapper | Stages 1–6 as one source: one-cycle `pcm_valid` at 48 kHz on the 100 MHz clock; holds the chain in reset until the mic clock is running | `integration/mic_pcm_source.v` |
| 8 | Test tone | 937.5 Hz sine (exactly FFT bin 10) from a 512-sample table | `fritz/pcm_sine_axi_source.sv` |
| 9 | Framing | Collects 512 PCM samples per frame and streams them to the FFT | `fritz/pcm_frame_buffer.sv` |
| 10 | FFT | Xilinx XFFT IP: 512-point, radix-2, fixed-point, scaled by 1/512, natural order. Configured once at reset | `fritz/fft_live_pipeline.sv`, IP `xfft_00` |
| 11 | FFT → display bridge | Stores one full FFT frame (bins 0–255) in a 2-bank BRAM so a new frame can be written while the last one is read. Counts dropped frames | `integration/fft_vga_frame_buffer.sv` |
| 12 | Spectrum | Power Re²+Im² per bin, bin 0 (DC) zeroed, each bar = max of 8 bins, height = 8·log2(power) (0–255, proportional to dB). Also reports the peak bin | `spectrum_processor.v` |
| 13 | Display | 640×480 @ 60 Hz timing, 25 MHz pixel clock; 32 gradient bars with faster rise than fall, peak caps, floor reflection, grid lines | `vga_timing.v`, `pll_25mhz.v`, `vga_bars.v` |
| 14 | Labels | Title, LIVE MIC / TEST TONE indicator, 0–24 kHz axis, 5×7 font ROM | `vga_labels.v`, `vga_font8x8.v` |
| — | Top level | Clocks, resets, SW0 source select, status LEDs | `integration/nexys_fft_vga_top.sv` |

### Key numbers

| | |
|---|---|
| Sample rate | 48 kHz (2.4 MHz PDM ÷ 50) |
| FFT | 512 points → 93.75 Hz per bin, ~94 frames/s |
| Bars | 32 × 8 bins = 750 Hz per bar, 0–24 kHz linear |
| Bar height | 8·log2(Re²+Im²), so 1 pixel ≈ 0.38 dB |
| Clocks | 100 MHz system, 25 MHz pixel (`pll_25mhz`), 24 MHz → 2.4 MHz mic (`clk_wiz_0`) |
| Video | 640×480 @ 60 Hz, 12-bit colour (4:4:4) |

### Clock-domain crossings

- **Mic → system:** async FIFO (`fifo_generator_0`), stage 4.
- **System → pixel:** bar heights are latched once per FFT frame and read by the VGA side; SW0 is double-flopped into the 100 MHz domain.

---

## 2. Who did what

The work was split along the signal path. Each person worked on their own
branch (`sam`, `fritz`, `ayla`), and the pieces were merged on the
`integration` branch.

### Sam Kochis: audio capture and filtering (branch `sam`)
- PDM microphone interface, mic clock generator and PDM capture
  (`pdm_mic_interface.v`, `mic_clock_generator.v`, `pdm_capture.v`).
- 3rd-order CIC decimator, decimation by 50 (`cic*.v`).
- 151-tap FIR filter (controller, datapath, sample buffer, coefficient ROM and
  `fir_coefficients.mem`), async FIFO bridge (`cic_fir_fifo.v`,
  `fifo_generator_0.xci`) and output scaling (`scaling.v`).
- Testbenches for every mic/CIC/FIR module (`sim/tb/cic*_tb.v`, `fir*_tb.v`,
  `pdm*_tb.v`, `mic_clock_generator_tb.v`).
- Python filter analysis: CIC frequency response against the mic datasheet,
  and CIC aliasing (`dsp_scripts/`).

### Fritz Illner: FFT (branch `fritz`)
- Live FFT pipeline: 512-sample framing and Xilinx XFFT configuration
  (`fritz/fft_live_pipeline.sv`, `fritz/pcm_frame_buffer.sv`).
- 937.5 Hz test-tone source used to check the FFT on its own
  (`fritz/pcm_sine_axi_source.sv`, `pcm_937hz_512.mem`).
- FFT → display frame buffer and the first Nexys top level
  (`integration/fft_vga_frame_buffer.sv`, `integration/nexys_fft_vga_top.sv`).
- Vivado build script, constraints, and the FFT-to-spectrum simulation
  (`scripts/build_nexys_tone.tcl`, `scripts/run_vga_bridge_xsim.tcl`,
  `sim/tb/tb_fft_to_ayla.v`, `BUILD_NEXYS_TONE.cmd`, `TEST_FFT_TO_AYLA.cmd`).
- Earlier, a UART bridge and PC receiver that checked the FFT output on a Zybo
  board. These are on the `fritz` branch and are not part of the final build.

### Ayla Tabi: spectrum, VGA display and integration (branches `ayla`, `integration`)
- Spectrum processor: power, DC removal, 8-bin grouping, log2 height, peak bin
  (`spectrum_processor.v`).
- VGA display: timing, 25 MHz PLL, bar renderer with attack/release smoothing,
  caps and reflection, text labels and font ROM (`vga_timing.v`,
  `pll_25mhz.v`, `vga_bars.v`, `vga_labels.v`, `vga_font8x8.v`).
- Mock FFT data and a Python reference model so the display could be built and
  tested before the FFT was ready (`sim/mocks/`, `scripts/gen_frames.py`,
  `board_test/`).
- Integration: wrapping Sam's chain as one 48 kHz PCM source
  (`mic_pcm_source.v`), wiring it into Fritz's top with the SW0 mic/tone
  switch, mic pin constraints, generating the clock and FIFO IP in the build
  script, and the prebuilt bitstream.
- Mic-chain testbench, IP stubs and PCM checker (`tb_mic_pcm_source.v`,
  `sim/stubs/ip_stubs.v`, `sim/check_mic_pcm.py`), and the VGA frame renderer
  (`tb_vga_frame.v`, `sim/render_frame.py`).

---

## 3. File structure

```
.
├── README.md
├── BUILD_NEXYS_TONE.cmd          # one-click Vivado build (Windows)
├── TEST_FFT_TO_AYLA.cmd          # one-click FFT → spectrum simulation (xsim)
├── bitstreams/
│   └── ec551_nexys_fft_vga.bit   # prebuilt bitstream for the Nexys A7-100T
├── constraints/
│   └── nexys_a7_fft_vga.xdc      # clock, SW0, LEDs, mic pins, VGA pins
├── rtl/
│   ├── integration/              # top level and glue between team members' blocks
│   │   ├── nexys_fft_vga_top.sv
│   │   ├── mic_pcm_source.v
│   │   └── fft_vga_frame_buffer.sv
│   ├── fritz/                    # FFT pipeline and test tone
│   │   ├── fft_live_pipeline.sv
│   │   ├── pcm_frame_buffer.sv
│   │   ├── pcm_sine_axi_source.sv
│   │   └── pcm_937hz_512.mem
│   ├── pdm_mic_interface.v       # Sam: mic capture
│   ├── mic_clock_generator.v
│   ├── pdm_capture.v
│   ├── cic.v  cic_integrate.v  cic_decimate.v  cic_comb.v      # Sam: CIC
│   ├── cic_fir_fifo.v  fifo_generator_0.xci                    # Sam: clock crossing
│   ├── fir.v  fir_controller.v  fir_datapath.v                 # Sam: FIR
│   ├── fir_sample_buffer.v  fir_coefficient_rom.v  fir_coefficients.mem
│   ├── scaling.v
│   ├── spectrum_processor.v      # Ayla: FFT bins → 32 bar heights
│   ├── vga_timing.v  pll_25mhz.v # Ayla: VGA
│   └── vga_bars.v  vga_labels.v  vga_font8x8.v
├── sim/
│   ├── tb/                       # testbenches (one per module, plus system-level)
│   ├── mocks/                    # mock FFT buffer and expected outputs
│   ├── stubs/ip_stubs.v          # behavioural stand-ins for Xilinx IP (Icarus)
│   ├── check_mic_pcm.py          # checks the mic chain's PCM output
│   └── render_frame.py           # turns a simulated VGA frame into a PNG
├── scripts/
│   ├── build_nexys_tone.tcl      # Vivado batch build (creates IP, synth, impl, bitstream)
│   ├── run_vga_bridge_xsim.tcl
│   ├── gen_frames.py             # Python reference model + mock FFT frames
│   ├── gen_font.py               # generates vga_font8x8.v
│   └── *.mem                     # generated test vectors
├── dsp_scripts/                  # Sam's CIC response / aliasing analysis
├── board_test/                   # backup VGA-only demo using mock spectrum data
└── test_vectors
```

---

## 4. Build and run

### Use the prebuilt bitstream
Open Vivado Hardware Manager, connect the Nexys A7 by USB and a monitor by VGA,
and program `bitstreams/ec551_nexys_fft_vga.bit`.

### Build from source
Needs Vivado 2024.1 or 2025.1. From the repo root:

```
BUILD_NEXYS_TONE.cmd
```

This generates the IP (`xfft_00`, `clk_wiz_0`, `fifo_generator_0`), then runs
synthesis, implementation and bitstream generation. Output goes to
`vivado_build/result/ec551_nexys_fft_vga.bit`. Check `timing_summary.rpt`
for negative slack before programming.

### On the board

| Control | Meaning |
|---------|---------|
| SW0 down | Live microphone |
| SW0 up | 937.5 Hz test tone, shown in bar 1 (second from left) |
| LD0 | Heartbeat |
| LD1 | PCM frames are reaching the FFT |
| LD2 | A VGA frame has been drawn |
| LD3 | A frame was dropped or the FIFO overflowed (should stay off) |

If the mic shows only noise, set `MIC_LRSEL` to 1 in
`rtl/integration/mic_pcm_source.v` and rebuild.

---

## 5. Verification

| What | How | Check |
|------|-----|-------|
| Mic/CIC/FIR modules | `sim/tb/*_tb.v` (Sam) | Per-module behaviour |
| Mic chain end to end | iverilog `sim/tb/tb_mic_pcm_source.v` + `sim/stubs/ip_stubs.v`, then `python sim/check_mic_pcm.py mic_pcm_out.txt 10` | PDM tone in → PCM at 48 kHz with the right frequency |
| FFT → spectrum | `TEST_FFT_TO_AYLA.cmd` (xsim) or iverilog `sim/tb/tb_fft_to_ayla.v` | Bin 10 tone → `TEST_PASS`, peak = 10, bar 1 lit |
| Spectrum processor | `sim/tb/tb_spectrum_processor.v` (run from `sim/mocks/`) | Bar heights match the Python model in `gen_frames.py` |
| VGA output | `sim/tb/tb_vga_frame.v` + `python sim/render_frame.py` | Renders one full 640×480 frame to a PNG |
| Display without FFT/mic | `board_test/` on the board | 24-frame mock spectrum animation |

The full design was built and run on the Nexys A7-100T with a VGA monitor.

---

## 6. AI use statement


We used AI tools during this project. All AI output was
reviewed, tested in simulation, and run on the board by the team member
responsible for that part.
