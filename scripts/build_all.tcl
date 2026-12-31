set lab_root [file normalize [file join [file dirname [info script]] ..]]
source [file join $lab_root scripts create_common.tcl]
foreach side {z7 s7} {
    set proj arty_${side}_duplex
    set xpr [file join $lab_root projects $proj ${proj}.xpr]
    if {[file exists $xpr]} {
        if {[llength [get_projects -quiet]]} {close_project}
        open_project $xpr
    } else {create_lab $lab_root $side}
    source [file join $lab_root scripts build_current.tcl]
    close_project
}
