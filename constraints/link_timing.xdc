# Process after board XDC. Incoming clock is an unrelated oscillator,
# running only during a peer packet. Crossings: stable RX snapshot +
# toggle, and the synchronized sideband. No claim of board timing signoff.
set_clock_groups -asynchronous -group [get_clocks -include_generated_clocks local_osc] -group [get_clocks peer_rx_clk]
set_false_path -from [get_ports {btn[*] peer_signal}]
# run_request crosses to the dynamically shifted TX clock through two
# ASYNC_REG stages. Check its first-stage exception/placement during
# implementation if needed; no broad exception between related TX clocks.
# Nominal centered receive assumption, data transitions 20..30 ns after
# each sample edge. Both edges. This is an illustrative budget only.
set_input_delay -clock peer_rx_clk -max 30.000 [get_ports {data[*] valid}]
set_input_delay -clock peer_rx_clk -min 20.000 [get_ports {data[*] valid}]
set_input_delay -clock peer_rx_clk -clock_fall -max 30.000 -add_delay [get_ports {data[*] valid}]
set_input_delay -clock peer_rx_clk -clock_fall -min 20.000 -add_delay [get_ports {data[*] valid}]
# Dynamic TX phase and external wiring need measured output timing.
# Do not waive output timing warnings or a clock routing DRC.
