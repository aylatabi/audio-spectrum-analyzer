# EC551 Nexys A7-100T — tone FFT + Ayla VGA + UART integration candidate

**Status: SOURCE PACKAGE PREPARED, NOT YET SYNTHESIZED/TESTED ON NEXYS.** The earlier Zybo real FFT and UART results remain valid for Zybo only.

This kit retains Fritz's proven 48 kHz PCM/FFT/UART modules and Ayla's `spectrum_processor`, `vga_timing`, `vga_bars`, `pll_25mhz` without modification, adding an FFT-to-VGA frame buffer and a new Nexys top-level. Sam's uploaded RTL is included unchanged for review but is **not** part of this bitstream: his `cic.v` is empty and `clk_wiz_0`/validated 48 kHz PCM completion are absent.

## Required software: Vivado 2025.1 installed at C:\Xilinx\2025.1 and Python 3.

### 1. Test the FFT-to-Ayla handshake first

Open PowerShell inside the extracted kit and run:

```powershell
.\TEST_FFT_TO_AYLA.cmd
```

In Vivado output, look for `TEST_PASS FFT->Ayla VGA buffer`. Check errors even if the wrapper command returns without error.

### 2. Build a bitstream for the FINAL target Nexys A7-100T

```powershell
.\BUILD_NEXYS_TONE.cmd
```

**This is a NEW build with device `xc7a100tcsg324-1`, not a Zybo XSA/bitstream.** Build artifacts land in `vivado_build/result/ec551_nexys_fft_vga.bit`; review `timing_summary.rpt` and `utilization.rpt`. Do not program the board if implementation fails or timing has negative WNS. The local computer running this package has not executed Xilinx Vivado, so a successful device-specific build is still REQUIRED.

### 3. Board-only test

Connect Nexys programming/UART USB and VGA monitor. Program new `.bit` in Vivado Hardware Manager. LED[0] blinks, LED[1] means UART has transmitted a frame, LED[2] means a VGA frame was calculated, LED[3] means there was a pipeline/frame drop. The VGA image should display a bar in frequency group 1 (FFT bin 10); it is smoothed and may reach its height gradually.

Inspect the COM port:

```powershell
py -3 -m serial.tools.list_ports -v
py -3 .\pc\receive_fft.py --port COM5 --baud 2000000 --max-frames 100
```

Replace `COM5` with the actual detected port. Confirm peak bin 10, 937.5 Hz, about 8192 magnitude, `CRC errors=0`. This is **direct FPGA UART D4**; there is no Zynq/Vitis/FSBL. Do not run the Zybo hardware launcher.

### 4. Microphone handoff

See `docs/SAM_HANDOFF.md`. Wait for Sam's complete PCM module before switching to live microphone. Do not claim microphone integration is done.

### 5. Ayla handoff

See `docs/AYLA_HANDOFF.md`. The original Ayla files are in `rtl/ayla/`; the original mock top and vectors are in `reference/`.

## Hardware cautions

No Pmod cable needed for same-board use. The onboard Nexys PDM microphone has CLK J5, DATA H5, LRSEL F5; mic source is not enabled in tone-only design. VGA uses Nexys physical VGA connector and requires a compatible monitor. Output uses Nexys direct USB-UART pin D4 at 2,000,000 baud; whether the board/host reliably sustain this configuration must be verified physically.

## Tests and provenance

`tests/test_bundle.py` validates basic package structure and pins (not functional RTL). `TEST_FFT_TO_AYLA.cmd` runs the actual RTL bridge/spectrum simulation on your Windows Vivado. Full real FFT + VGA synthesis/physical testing still open. The original two zip snapshots are preserved via file hashes in `manifest.json`.

### If you only have the Zybo today

Do not try to flash a `.bit` built for the Nexys to the Zybo. Run `TEST_FFT_TO_AYLA.cmd` and `BUILD_NEXYS_TONE.cmd` on your Windows PC without a board attached. Save the resulting Nexys-specific bitstream to test when the team provides the Nexys. Your successful Zybo hardware test remains an independent reference.
