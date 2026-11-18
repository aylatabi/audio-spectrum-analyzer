# Vivado 2025.1, target XC7A100T, no Zynq. Execute in batch from any cwd.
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
    rtl/fritz/uart_tx.sv
    rtl/fritz/fft_uart_bridge.sv
    rtl/fritz/pcm_frame_buffer.sv
    rtl/fritz/pcm_sine_axi_source.sv
    rtl/fritz/fft_live_pipeline.sv
    rtl/ayla/pll_25mhz.v
    rtl/ayla/spectrum_processor.v
    rtl/ayla/vga_bars.v
    rtl/ayla/vga_timing.v
    rtl/integration/fft_vga_frame_buffer.sv
    rtl/integration/nexys_fft_vga_top.sv
} {
    add_files -fileset sources_1 -norecurse [file join $root $f]
}
set tone_file [file join $root reference pcm_937hz_512.mem]
add_files -fileset sources_1 -norecurse $tone_file
set_property file_type {Memory Initialization Files} [get_files $tone_file]
add_files -fileset constrs_1 -norecurse [file join $root constraints nexys_a7_fft_vga_tone.xdc]

create_ip -name xfft -vendor xilinx.com -library ip -version 9.1 -module_name xfft_00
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
generate_target all [get_ips xfft_00]
set_property top nexys_fft_vga_top [get_filesets sources_1]
update_compile_order -fileset sources_1
puts "EC551: Starting Nexys A7-100T tone+FFT+VGA+UART synthesis..."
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
puts "EC551: Review timing_summary.rpt before programming. NO HARDWARE TEST CLAIMED."
