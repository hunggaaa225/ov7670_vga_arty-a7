set here [file dirname [file normalize [info script]]]
set root [file dirname [file dirname $here]]
open_project [file join $root vivado_ddr3 ov7670_ddr3.xpr]
foreach n {clocks.sv debounce.sv sccb_master.sv vga_sync.sv ov7670_controller.sv sccb_verify.sv capture_rgb565.sv ddr_video.sv video_lines.sv rgb565_dither.sv top.sv} {add_files [file join $here $n]}
add_files -fileset constrs_1 [file join $here pins.xdc]
add_files -fileset constrs_1 [file join $here cdc.xdc]
set_property USED_IN_SYNTHESIS false [get_files cdc.xdc]
set_property PROCESSING_ORDER LATE [get_files cdc.xdc]
set_property top top [get_filesets sources_1]
update_compile_order -fileset sources_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {error "Synthesis failed"}
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {error "Implementation failed"}
open_run impl_1
report_timing_summary -file [file join $here timing_summary.rpt]
report_utilization -file [file join $here utilization.rpt]
report_drc -file [file join $here drc.rpt]
report_cdc -file [file join $here cdc.rpt]
puts "DDR3_640_BITSTREAM_READY"
close_project
