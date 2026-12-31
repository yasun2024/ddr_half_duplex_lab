set lab_root [file normalize [file join [file dirname [info script]] ..]]
source [file join $lab_root scripts create_common.tcl]
create_lab $lab_root z7
