# tiep_impl_v3.tcl - chay tiep synth/impl/bit/XSA cho project v2 bi ngat. -tclargs <PRJ_DIR> [JOBS]
set P [lindex $argv 0]
set J [expr {[llength $argv] > 1 ? [lindex $argv 1] : 2}]
open_project $P/nvdla_hdmi_v3.xpr
foreach r [get_runs -filter {IS_SYNTHESIS && NAME != synth_1}] {
  if {[get_property PROGRESS $r] ne "100%"} { puts "RESET $r"; reset_run $r }
}
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} { reset_run synth_1; launch_runs synth_1 -jobs $J; wait_on_run synth_1 }
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} { error "SYNTH FAIL" }
set_property strategy Performance_Explore [get_runs impl_1]
reset_run impl_1
launch_runs impl_1 -to_step write_bitstream -jobs $J
wait_on_run impl_1
open_run impl_1
report_utilization -file $P/util_impl.txt
report_utilization -hierarchical -hierarchical_depth 2 -file $P/util_impl_hier.txt
report_timing_summary -max_paths 20 -file $P/timing_impl.txt
report_clock_interaction -file $P/clock_interaction.txt
report_pulse_width -file $P/pulse_width.txt
write_hw_platform -fixed -include_bit -force $P/nvdla_hdmi_v3.xsa
puts "XONG: $P"
