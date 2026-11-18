# Vivado 2024.1/2025.1: no XFFT IP required for this focused handshake test.
set root [file normalize [file join [file dirname [info script]] ..]]
set test_project [file join $root vivado_build bridge_sim]
create_project ec551_bridge_sim $test_project -part xc7a100tcsg324-1 -force
foreach f {
 rtl/integration/fft_vga_frame_buffer.sv
 rtl/spectrum_processor.v
 sim/tb/tb_fft_to_ayla.v
} {add_files -fileset sim_1 [file join $root $f]}
set_property top tb_fft_to_ayla [get_filesets sim_1]
update_compile_order -fileset sim_1
launch_simulation
run 200 us
close_sim
puts "EC551: Inspect simulator output for TEST_PASS. Simulation reaching end without TEST_PASS is NOT acceptance."
