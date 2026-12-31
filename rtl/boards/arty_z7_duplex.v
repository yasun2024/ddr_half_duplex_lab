`timescale 1ns/1ps
module arty_z7_duplex(
    input wire osc_pin,
    input wire [3:0] btn,
    input wire peer_clock,peer_signal, // S7 clock, S7 REQUEST
    output wire own_clock,local_signal, // Z7 clock, GRANT
    inout wire [3:0] data,
    inout wire valid,
    output wire [3:0] led
);
    link_board #(.COORDINATOR(1),.INPUT_PERIOD(8.0),.MULT(8.0),
      .SERIAL_DIV(50.0),.WORD_DIV(100),.CENTER_STEPS(16'd1400),.BUTTON_STEPS(16'd56)) u_board(
        .osc_pin(osc_pin),.btn(btn),.peer_clock(peer_clock),.peer_signal(peer_signal),
        .own_clock(own_clock),.local_signal(local_signal),.data(data),.valid(valid),.led(led));
endmodule
