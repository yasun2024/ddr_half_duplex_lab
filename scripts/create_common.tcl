# Vivado 2022.2; plain part-based project, no board files required.
proc make_debug {} {
    create_ip -name vio -vendor xilinx.com -library ip -module_name link_vio
    set ins {16 32 16 32 32 32 32 128}
    set outs {1 1 1 16}
    set cfg [list CONFIG.C_NUM_PROBE_IN [llength $ins] CONFIG.C_NUM_PROBE_OUT [llength $outs]]
    set i 0
    foreach w $ins {lappend cfg CONFIG.C_PROBE_IN${i}_WIDTH $w; incr i}
    set i 0
    foreach w $outs {lappend cfg CONFIG.C_PROBE_OUT${i}_WIDTH $w; incr i}
    set_property -dict $cfg [get_ips link_vio]
    generate_target all [get_ips link_vio]

    create_ip -name ila -vendor xilinx.com -library ip -module_name link_ila
    set widths {16 3 3 3 1 1 1 32 16 8 1 32 32 32 32 1 128}
    set cfg [list CONFIG.C_NUM_OF_PROBES [llength $widths] CONFIG.C_DATA_DEPTH 1024]
    set i 0
    foreach w $widths {lappend cfg CONFIG.C_PROBE${i}_WIDTH $w; incr i}
    set_property -dict $cfg [get_ips link_ila]
    generate_target all [get_ips link_ila]
}
proc create_lab {root side} {
    if {$side eq "z7"} {
        set proj arty_z7_duplex; set part xc7z010clg400-1
    } elseif {$side eq "s7"} {
        set proj arty_s7_duplex; set part xc7s25csga324-1
    } else {error "Expected z7 or s7"}
    if {[llength [get_projects -quiet]]} {close_project}
    set dir [file join $root projects $proj]
    if {[file exists [file join $dir ${proj}.xpr]]} {
        error "Project already exists; open its XPR instead ($dir)."
    }
    file mkdir $dir
    create_project $proj $dir -part $part
    set_property target_language Verilog [current_project]
    set_property simulator_language Mixed [current_project]
    set common [glob -directory [file join $root rtl common] *.v]
    lappend common [file join $root rtl common pattern.vh]
    add_files -norecurse -fileset sources_1 $common
    add_files -norecurse -fileset sources_1 [glob -directory [file join $root rtl link] *.v]
    add_files -norecurse -fileset sources_1 [list [file join $root rtl boards link_board.v] [file join $root rtl boards ${proj}.v]]
    set_property include_dirs [list [file join $root rtl common]] [get_filesets sources_1]
    set_property include_dirs [list [file join $root rtl common]] [get_filesets sim_1]
    add_files -norecurse -fileset constrs_1 [list [file join $root constraints ${proj}.xdc] [file join $root constraints link_timing.xdc]]
    set_property PROCESSING_ORDER LATE [get_files link_timing.xdc]
    set_property top $proj [get_filesets sources_1]
    make_debug
    add_files -norecurse -fileset sim_1 [glob -directory [file join $root sim] *.v]
    set_property top tb_duplex_link [get_filesets sim_1]
    set_property xsim.simulate.runtime {0ns} [get_filesets sim_1]
    update_compile_order -fileset sources_1
    update_compile_order -fileset sim_1
    puts "Created [file join $dir ${proj}.xpr]"
}
