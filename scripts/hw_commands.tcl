# Source AFTER opening/programming targets in Hardware Manager.
# Explicitly pass the selected hw_device object; never accidentally drive
# another FPGA. Probe lookup uses the actual VIO probe name in the LTX.
proc lab_vio_probe {dev leaf} {
    set vios [get_hw_vios -of_objects $dev]
    if {[llength $vios] != 1} { error "Expected one VIO on $dev; got $vios" }
    set hits {}
    foreach p [get_hw_probes -of_objects $vios] {
        set n [get_property NAME $p]
        # Vivado may append a bus range, e.g. vio_steps[15:0].
        regsub {\[[0-9]+(:[0-9]+)?\]$} $n {} n
        if {[file tail $n] eq $leaf} { lappend hits $p }
    }
    if {[llength $hits] != 1} {
        error "Probe $leaf not unique/found. Inspect get_hw_probes -of_objects $vios; use VIO GUI if names differ."
    }
    return [lindex $hits 0]
}
proc lab_vio_set {dev leaf value} {
    set p [lab_vio_probe $dev $leaf]
    set_property OUTPUT_VALUE $value $p
    commit_hw_vio [get_hw_vios -of_objects $dev]
}
proc lab_pulse {dev leaf} {
    lab_vio_set $dev $leaf 0
    lab_vio_set $dev $leaf 1
    lab_vio_set $dev $leaf 0
}
proc lab_send {dev} { lab_pulse $dev vio_send }
proc lab_shift {dev direction steps} {
    if {![string is integer -strict $steps] || $steps < 0 || $steps > 65535} {
        error "steps must be an integer in 0..65535"
    }
    if {$direction ni {+ -}} { error "direction must be + or -" }
    lab_vio_set $dev vio_steps [format %04X $steps]
    if {$direction eq "+"} { lab_pulse $dev vio_plus } else { lab_pulse $dev vio_minus }
}
proc lab_read {dev leaf} {
    refresh_hw_vio [get_hw_vios -of_objects $dev]
    return [get_property INPUT_VALUE [lab_vio_probe $dev $leaf]]
}
