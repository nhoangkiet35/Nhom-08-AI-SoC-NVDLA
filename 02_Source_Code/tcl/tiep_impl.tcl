# tiep_impl.tcl - chay tiep synth/impl/bit/XSA cho ../../03_vivado/project neu bi ngat (duong dan tuong doi). -tclargs [JOBS=2]
set TCLD  [file normalize [file dirname [info script]]]
set FINAL [file normalize $TCLD/../..]
set P     $FINAL/03_vivado/project
set OUT   $FINAL/03_vivado/ket_qua
set J     [expr {[llength $argv] > 0 ? [lindex $argv 0] : 2}]
set_param board.repoPaths [list $TCLD/board_files]
open_project $P/nvdla_hdmi_v3.xpr
foreach r [get_runs -filter {IS_SYNTHESIS && NAME != synth_1}] {
  if {[get_property PROGRESS $r] ne "100%"} { puts "RESET $r"; reset_run $r }
}
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} { reset_run synth_1; launch_runs synth_1 -jobs $J; wait_on_run synth_1 }
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} { error "SYNTH FAIL" }
set_property strategy Performance_Explore [get_runs impl_1]
set_property STEPS.POST_ROUTE_PHYS_OPT_DESIGN.IS_ENABLED true [get_runs impl_1]
set_property STEPS.POST_ROUTE_PHYS_OPT_DESIGN.ARGS.DIRECTIVE AggressiveExplore [get_runs impl_1]
reset_run impl_1
launch_runs impl_1 -to_step write_bitstream -jobs $J
wait_on_run impl_1
open_run impl_1
file mkdir $OUT
report_utilization -file $OUT/util_impl.txt
report_utilization -hierarchical -hierarchical_depth 2 -file $OUT/util_impl_hier.txt
report_timing_summary -max_paths 20 -file $OUT/timing_impl.txt
report_clock_interaction -file $OUT/clock_interaction.txt
report_pulse_width -file $OUT/pulse_width.txt
write_hw_platform -fixed -include_bit -force $OUT/nvdla_hdmi_v3.xsa
file copy -force [get_property DIRECTORY [get_runs impl_1]]/nvdla_hdmi_bd_wrapper.bit $OUT/
file copy -force [lindex [get_files -all nvdla_hdmi_bd.hwh] 0] $OUT/
puts "XONG: WNS [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]"
