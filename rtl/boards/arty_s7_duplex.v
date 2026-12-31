`timescale 1ns/1ps
module arty_s7_duplex(
    input wire osc_pin,
    input wire [3:0] btn,
    input wire peer_clock,peer_signal, // Z7 clock, GRANT
    output wire own_clock,local_signal, // S7 clock, REQUEST
    inout wire [3:0] data,
    inout wire valid,
    output wire [3:0] led
);
    link_board #(.COORDINATOR(0),.INPUT_PERIOD(83.333),.MULT(60.0),
      .SERIAL_DIV(36.0),.WORD_DIV(72),.CENTER_STEPS(16'd1008),.BUTTON_STEPS(16'd40)) u_board(
        .osc_pin(osc_pin),.btn(btn),.peer_clock(peer_clock),.peer_signal(peer_signal),
        .own_clock(own_clock),.local_signal(local_signal),.data(data),.valid(valid),.led(led));
endmodule
