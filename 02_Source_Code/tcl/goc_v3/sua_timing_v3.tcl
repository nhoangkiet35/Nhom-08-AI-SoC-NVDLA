# sua_timing_v3.tcl - post-route phys_opt cho impl_1 v3 khi WNS am nho, ghi lai bit/XSA/report. -tclargs <PRJ_DIR>
set P [lindex $argv 0]
open_project $P/nvdla_hdmi_v3.xpr
open_run impl_1
set R [get_property DIRECTORY [get_runs impl_1]]
foreach d {AggressiveExplore AlternateFlowWithRetiming AggressiveFanoutOpt} {
  if {[get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]] >= 0} break
  puts "PHYS_OPT $d"; phys_opt_design -directive $d
  puts "WNS sau $d: [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]"
}
if {[get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]] < 0} {
  route_design -directive Explore
  puts "WNS sau route Explore: [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]"
}
write_checkpoint -force $R/nvdla_hdmi_bd_wrapper_routed_fix.dcp
write_bitstream -force $R/nvdla_hdmi_bd_wrapper.bit
report_utilization -file $P/util_impl.txt
report_utilization -hierarchical -hierarchical_depth 2 -file $P/util_impl_hier.txt
report_timing_summary -max_paths 20 -file $P/timing_impl.txt
report_clock_interaction -file $P/clock_interaction.txt
report_pulse_width -file $P/pulse_width.txt
write_hw_platform -fixed -include_bit -force $P/nvdla_hdmi_v3.xsa
puts "XONG_FIX: [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]"
