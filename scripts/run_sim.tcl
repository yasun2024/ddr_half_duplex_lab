if {![info exists lab_tb]} {set lab_tb tb_duplex_link}
if {$lab_tb ni {tb_phase_ctrl tb_tx_pattern tb_rx_checker tb_duplex_control tb_rx_monitor tb_duplex_link}} {
    error "Unknown test $lab_tb"
}
set_property top $lab_tb [get_filesets sim_1]
set_property xsim.simulate.runtime {0ns} [get_filesets sim_1]
launch_simulation
add_wave [get_objects -r /*]
run all
