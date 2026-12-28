set here [file dirname [file normalize [info script]]]
set root [file dirname [file dirname $here]]
create_project ov7670_ddr3 [file join $root vivado_ddr3] -part xc7a35ticsg324-1L
set_property target_language Verilog [current_project]
set_property XPM_LIBRARIES {XPM_CDC XPM_FIFO XPM_MEMORY} [current_project]
create_ip -name mig_7series -vendor xilinx.com -library ip -version 4.2 -module_name ddr3_mig
set_property CONFIG.XML_INPUT_FILE [file join $here mig.prj] [get_ips ddr3_mig]
generate_target all [get_ips ddr3_mig]
puts "DDR3_IP_GENERATED"
close_project
