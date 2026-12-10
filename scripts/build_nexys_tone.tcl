# Build the Nexys A7-100T demo: mic/tone -> XFFT -> 32-bar VGA.
# Vivado 2024.1 or 2025.1, part xc7a100tcsg324-1. Run in batch from any cwd:
#   vivado -mode batch -source scripts/build_nexys_tone.tcl
set root [file normalize [file join [file dirname [info script]] ..]]
set build [file join $root vivado_build]
set project [file join $build project]
set result [file join $build result]
file mkdir $build
file mkdir $result
create_project ec551_nexys_fft_vga $project -part xc7a100tcsg324-1 -force
set_property target_language Verilog [current_project]
set_property simulator_language Mixed [current_project]
foreach f {
    rtl/fritz/pcm_frame_buffer.sv
    rtl/fritz/pcm_sine_axi_source.sv
    rtl/fritz/fft_live_pipeline.sv
    rtl/pll_25mhz.v
    rtl/spectrum_processor.v
    rtl/vga_bars.v
    rtl/vga_labels.v
    rtl/vga_font8x8.v
    rtl/vga_timing.v
    rtl/mic_clock_generator.v
    rtl/pdm_capture.v
    rtl/pdm_mic_interface.v
    rtl/cic.v
    rtl/cic_integrate.v
    rtl/cic_decimate.v
    rtl/cic_comb.v
    rtl/cic_fir_fifo.v
    rtl/fir.v
    rtl/fir_controller.v
    rtl/fir_datapath.v
    rtl/fir_sample_buffer.v
    rtl/fir_coefficient_rom.v
    rtl/scaling.v
    rtl/integration/mic_pcm_source.v
    rtl/integration/fft_vga_frame_buffer.sv
    rtl/integration/nexys_fft_vga_top.sv
} {
    add_files -fileset sources_1 -norecurse [file join $root $f]
}
foreach m {rtl/fritz/pcm_937hz_512.mem rtl/fir_coefficients.mem} {
    set mf [file join $root $m]
    add_files -fileset sources_1 -norecurse $mf
    set_property file_type {Memory Initialization Files} [get_files $mf]
}
add_files -fileset constrs_1 -norecurse [file join $root constraints nexys_a7_fft_vga.xdc]

# --- IP cores (generated here so the build doesn't depend on .xci versions) ---
create_ip -name xfft -vendor xilinx.com -library ip -module_name xfft_00
set_property -dict [list \
    CONFIG.transform_length {512} \
    CONFIG.run_time_configurable_transform_length {false} \
    CONFIG.implementation_options {radix_2_burst_io} \
    CONFIG.data_format {fixed_point} \
    CONFIG.input_width {16} \
    CONFIG.phase_factor_width {16} \
    CONFIG.scaling_options {scaled} \
    CONFIG.aresetn {true} \
    CONFIG.rounding_modes {convergent_rounding} \
    CONFIG.output_ordering {natural_order} \
    CONFIG.throttle_scheme {nonrealtime} \
] [get_ips xfft_00]

# Sam's mic clock: 100 MHz -> 24 MHz. Global_buffer input: the 100 MHz pin
# already feeds pll_25mhz, so no second input buffer here.
create_ip -name clk_wiz -vendor xilinx.com -library ip -module_name clk_wiz_0
set_property -dict [list \
    CONFIG.PRIM_IN_FREQ {100.000} \
    CONFIG.PRIM_SOURCE {Global_buffer} \
    CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {24.000} \
    CONFIG.USE_RESET {false} \
    CONFIG.USE_LOCKED {true} \
] [get_ips clk_wiz_0]

# Sam's CIC -> FIR crossing FIFO (same settings as his fifo_generator_0.xci).
create_ip -name fifo_generator -vendor xilinx.com -library ip -module_name fifo_generator_0
set_property -dict [list \
    CONFIG.Fifo_Implementation {Independent_Clocks_Distributed_RAM} \
    CONFIG.Performance_Options {First_Word_Fall_Through} \
    CONFIG.Input_Data_Width {18} \
    CONFIG.Input_Depth {16} \
    CONFIG.Output_Data_Width {18} \
    CONFIG.Overflow_Flag {true} \
    CONFIG.Underflow_Flag {true} \
] [get_ips fifo_generator_0]

generate_target all [get_ips]
set_property top nexys_fft_vga_top [get_filesets sources_1]
update_compile_order -fileset sources_1
puts "EC551: Starting Nexys A7-100T mic/tone + FFT + VGA synthesis..."
launch_runs synth_1 -jobs 4
wait_on_run synth_1
puts "EC551: Synthesis status: [get_property STATUS [get_runs synth_1]]"
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {
    error "Synthesis did not reach 100%; check Vivado project run log"
}
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
puts "EC551: Implementation status: [get_property STATUS [get_runs impl_1]]"
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {
    error "Implementation did not reach 100%; check Vivado project run log"
}
open_run impl_1
report_timing_summary -file [file join $result timing_summary.rpt]
report_utilization -file [file join $result utilization.rpt]
set bits [glob -nocomplain [file join $project ec551_nexys_fft_vga.runs impl_1 *.bit]]
if {[llength $bits] != 1} {error "Expected exactly one bitstream, found [llength $bits]"}
file copy -force [lindex $bits 0] [file join $result ec551_nexys_fft_vga.bit]
puts "EC551: BITSTREAM CREATED at [file join $result ec551_nexys_fft_vga.bit]"
puts "EC551: Review timing_summary.rpt before programming."
