`timescale 1ns/1ps
// Hardware wrapper: all behavior is in link_endpoint. Identical VIO/ILA
// configuration on both boards, clocked by the local fixed 10 MHz clock.
module link_board #(
    parameter integer COORDINATOR=1,
    parameter real INPUT_PERIOD=8.0,
    parameter real MULT=8.0,
    parameter real SERIAL_DIV=50.0,
    parameter integer WORD_DIV=100,
    parameter [15:0] CENTER_STEPS=16'd1400,
    parameter [15:0] BUTTON_STEPS=16'd56
)(
    input wire osc_pin,
    input wire [3:0] btn,
    input wire peer_clock,peer_signal,
    output wire own_clock,local_signal,
    inout wire [3:0] data,
    inout wire valid,
    output wire [3:0] led
);
    wire clk,vio_send,vio_plus,vio_minus;
    wire [15:0] vio_steps,status,remaining_steps;
    wire [2:0] arbitration_state,tx_state,phase_state;
    wire psen,psdone,psincdec,word_valid,rx_event;
    wire [7:0] tx_word;
    wire signed [31:0] phase_position;
    wire [31:0] tx_packets,rx_good,rx_bad,rx_errors;
    wire [127:0] rx_payload;
    link_endpoint #(.COORDINATOR(COORDINATOR),.INPUT_PERIOD(INPUT_PERIOD),
      .MULT(MULT),.SERIAL_DIV(SERIAL_DIV),.WORD_DIV(WORD_DIV),
      .CENTER_STEPS(CENTER_STEPS),.BUTTON_STEPS(BUTTON_STEPS)) u_endpoint(
        .osc_pin(osc_pin),.btn(btn),.cmd_send(vio_send),.cmd_plus(vio_plus),
        .cmd_minus(vio_minus),.cmd_steps(vio_steps),.peer_clock(peer_clock),
        .peer_signal(peer_signal),.own_clock(own_clock),.local_signal(local_signal),
        .data(data),.valid(valid),.led(led),.debug_clk(clk),.status(status),
        .arbitration_state(arbitration_state),.tx_state(tx_state),.phase_state(phase_state),
        .psen(psen),.psdone(psdone),.psincdec(psincdec),.phase_position(phase_position),
        .remaining_steps(remaining_steps),.tx_word(tx_word),.word_valid(word_valid),
        .tx_packets(tx_packets),.rx_good(rx_good),.rx_bad(rx_bad),.rx_errors(rx_errors),
        .rx_payload(rx_payload),.rx_event(rx_event));
    link_vio u_vio(
        .clk(clk),.probe_in0(status),.probe_in1(phase_position),
        .probe_in2(remaining_steps),.probe_in3(tx_packets),.probe_in4(rx_good),
        .probe_in5(rx_bad),.probe_in6(rx_errors),.probe_in7(rx_payload),
        .probe_out0(vio_send),.probe_out1(vio_plus),.probe_out2(vio_minus),
        .probe_out3(vio_steps));
    link_ila u_ila(
        .clk(clk),.probe0(status),.probe1(arbitration_state),
        .probe2(tx_state),.probe3(phase_state),.probe4(psen),
        .probe5(psdone),.probe6(psincdec),.probe7(phase_position),
        .probe8(remaining_steps),.probe9(tx_word),.probe10(word_valid),
        .probe11(tx_packets),.probe12(rx_good),.probe13(rx_bad),
        .probe14(rx_errors),.probe15(rx_event),.probe16(rx_payload));
endmodule
