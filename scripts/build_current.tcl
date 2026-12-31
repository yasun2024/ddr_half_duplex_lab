# Open one generated .xpr first. Run from the Vivado Tcl console or batch.
# This intentionally does not waive DRCs or timing failures.
set lab_root [file normalize [file join [file dirname [info script]] ..]]
set proj [get_property NAME [current_project]]
if {$proj ni {arty_z7_duplex arty_s7_duplex}} { error "Open one of the lab projects first." }
set dest [file join $lab_root output $proj]
file mkdir $dest
launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {![string match "*Complete*" [get_property STATUS [get_runs synth_1]]]} {
    error "Synthesis failed. Inspect synth_1/runme.log."
}
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {![string match "*Complete*" [get_property STATUS [get_runs impl_1]]]} {
    error "Implementation/bitstream failed. Inspect impl_1/runme.log."
}
open_run impl_1
report_clocks -file [file join $dest clocks.rpt]
report_timing_summary -report_unconstrained -file [file join $dest timing.rpt]
report_utilization -file [file join $dest utilization.rpt]
report_drc -file [file join $dest drc.rpt]
write_debug_probes -force [file join $dest ${proj}.ltx]
set bit [file join [get_property DIRECTORY [get_runs impl_1]] ${proj}.bit]
file copy -force $bit [file join $dest ${proj}.bit]
puts "Bitstream and probes: $dest"
puts "Review timing.rpt and drc.rpt before programming."
