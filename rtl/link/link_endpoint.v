`timescale 1ns/1ps
// Hardware common to BOTH boards. No clock or data output is ever
// connected to another actively driven output by design.
module link_endpoint #(
    parameter integer COORDINATOR=1,
    parameter real INPUT_PERIOD=8.0,
    parameter real MULT=8.0,
    parameter real SERIAL_DIV=50.0,
    parameter integer WORD_DIV=100,
    parameter [15:0] CENTER_STEPS=16'd1400,
    parameter [15:0] BUTTON_STEPS=16'd56,
    parameter integer DEBOUNCE_CYCLES=100000
)(
    input wire osc_pin,
    input wire [3:0] btn,
    input wire cmd_send,cmd_plus,cmd_minus,
    input wire [15:0] cmd_steps,
    input wire peer_clock,peer_signal,
    output wire own_clock,local_signal,
    inout wire [3:0] data,
    inout wire valid,
    output wire [3:0] led,
    output wire debug_clk,
    output wire [15:0] status,
    output wire [2:0] arbitration_state,tx_state,phase_state,
    output wire psen,psdone,psincdec,
    output wire signed [31:0] phase_position,
    output wire [15:0] remaining_steps,
    output wire [7:0] tx_word,
    output wire word_valid,
    output wire [31:0] tx_packets,rx_good,rx_bad,rx_errors,
    output wire [127:0] rx_payload,
    output wire rx_event
);
    wire clk,serial_clk,forward_clk,locked,mmcm_reset;
    wire reset,forward_reset;
    link_clocking #(.INPUT_PERIOD(INPUT_PERIOD),.MULT(MULT),
                    .SERIAL_DIV(SERIAL_DIV),.WORD_DIV(WORD_DIV))
        u_clocking(.osc_pin(osc_pin),.reset_button(btn[3]),.psen(psen),
          .psincdec(psincdec),.psdone(psdone),.clk_word(clk),
          .clk_serial(serial_clk),.clk_forward(forward_clk),
          .locked(locked),.mmcm_reset(mmcm_reset));
    wire raw_reset=mmcm_reset | !locked;
    reset_sync u_reset(.clk(clk),.async_reset(raw_reset),.reset(reset));
    reset_sync u_forward_reset(.clk(forward_clk),.async_reset(raw_reset),.reset(forward_reset));
    assign debug_clk=clk;

    // Receive clock is only present during peer bursts. Independent
    // domain and reset; no logic in the RX domain is used for arbitration.
    wire rx_clock_in,rx_clk,rx_reset;
    IBUF u_rx_ibuf(.I(peer_clock),.O(rx_clock_in));
    BUFG u_rx_buf(.I(rx_clock_in),.O(rx_clk));
    reset_sync u_receive_reset(.clk(rx_clk),.async_reset(raw_reset),.reset(rx_reset));

    (* ASYNC_REG="TRUE" *) reg [1:0] peer_sync=0;
    always @(posedge clk or posedge reset)
        if(reset) peer_sync<=0;
        else peer_sync<={peer_sync[0],peer_signal};
    wire peer=peer_sync[1];

    wire [2:0] press;
    genvar i;
    generate for(i=0;i<3;i=i+1) begin : g_button
        button_pulse #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) u_btn(
            .clk(clk),.reset(reset),.button(btn[i]),.pulse(press[i]));
    end endgenerate
    reg [2:0] cmd_prev=0;
    wire [2:0] cmd={cmd_minus,cmd_plus,cmd_send};
    wire [2:0] command_edge=cmd & ~cmd_prev;
    always @(posedge clk) cmd_prev<=cmd;
    wire send_cmd=press[0] | command_edge[0];
    wire plus_cmd=press[1] | command_edge[1];
    wire minus_cmd=press[2] | command_edge[2];

    wire phase_busy,phase_done,phase_fault;
    wire arb_idle,tx_start,tx_owned,tx_abort,pending,arb_rejected;
    wire engine_busy,engine_done,engine_oe,run_request,arb_signal;
    reg centered=0,centering=0,phase_start=0,phase_dir=0,phase_rejected=0;
    reg [15:0] phase_steps=0;
    wire ready=centered && !phase_fault && !reset;
    wire command_ready=ready && !phase_busy && !phase_start;
    always @(posedge clk) begin
        if(reset) begin
            centered<=0; centering<=0; phase_start<=0; phase_dir<=0;
            phase_steps<=0; phase_rejected<=0;
        end else begin
            phase_start<=0;
            if(!centered && !centering && !phase_fault) begin
                phase_steps<=CENTER_STEPS; phase_dir<=1;
                phase_start<=1; centering<=1;
            end else if(centering && phase_done) begin
                centered<=1; centering<=0;
            end else if(plus_cmd || minus_cmd) begin
                // A send has priority over a phase command; no motion
                // of the clock while a local transmission is pending.
                if(command_ready && arb_idle && !engine_busy && !send_cmd &&
                   !(plus_cmd && minus_cmd)) begin
                    phase_dir<=plus_cmd;
                    phase_steps<=(|press[2:1])?BUTTON_STEPS:cmd_steps;
                    phase_start<=1; phase_rejected<=0;
                end else phase_rejected<=1;
            end
        end
    end
    mmcm_phase_ctrl u_phase(
        .clk(clk),.reset(reset),.start(phase_start),.direction(phase_dir),
        .steps(phase_steps),.psdone(psdone),.psen(psen),.psincdec(psincdec),
        .busy(phase_busy),.done(phase_done),.fault(phase_fault),
        .phase_position(phase_position),.remaining_steps(remaining_steps),.state(phase_state));

    link_arbiter #(.COORDINATOR(COORDINATOR)) u_arbiter(
        .clk(clk),.reset(reset),.ready(command_ready),.send_cmd(send_cmd),
        .peer_signal(peer),.tx_done(engine_done),
        .local_signal(arb_signal),.tx_start(tx_start),.tx_owned(tx_owned),
        .tx_abort(tx_abort),.idle(arb_idle),.pending(pending),
        .rejected(arb_rejected),.state(arbitration_state));
    // Force inactive sideband when this local clock/reset is not safe.
    assign local_signal=arb_signal && !reset && !raw_reset;
    burst_tx u_engine(
        .clk(clk),.reset(reset),.start(tx_start),.abort(tx_abort),
        .oe(engine_oe),.clock_run(run_request),.busy(engine_busy),
        .done(engine_done),.tx_packets(tx_packets),
        .early(tx_word[7:4]),.late(tx_word[3:0]),.word_valid(word_valid),
        .state(tx_state));
    // Raw GRANT is used only as a fail-safe DISABLE on S7: a falling grant
    // must stop driving immediately even before its synchronizer settles.
    // It cannot enable the bus by itself; tx_owned requires synced grant.
    wire drive_enable=ready && !raw_reset && engine_oe && tx_owned &&
                      ((COORDINATOR!=0) || peer_signal);
    wire forward_run=run_request && drive_enable;
    parked_clock u_clock_pin(.clk_shifted(forward_clk),.reset(forward_reset),
                            .run_request(forward_run),.pin(own_clock));

    wire [4:0] rise,fall;
    generate for(i=0;i<4;i=i+1) begin : g_data
        ddr_lane u_lane(.tx_serial(serial_clk),.tx_word(clk),.tx_reset(reset),
           .drive_enable(drive_enable),.first_bit(tx_word[4+i]),.second_bit(tx_word[i]),
           .rx_clk(rx_clk),.rx_reset(rx_reset),.pad(data[i]),.rise(rise[i]),.fall(fall[i]));
    end endgenerate
    ddr_lane u_valid(.tx_serial(serial_clk),.tx_word(clk),.tx_reset(reset),
       .drive_enable(drive_enable),.first_bit(word_valid),.second_bit(word_valid),
       .rx_clk(rx_clk),.rx_reset(rx_reset),.pad(valid),.rise(rise[4]),.fall(fall[4]));
    rx_monitor u_monitor(
        .rx_clk(rx_clk),.rx_reset(rx_reset),.rise_data(rise[3:0]),.fall_data(fall[3:0]),
        .rise_valid(rise[4]),.fall_valid(fall[4]),.local_clk(clk),.local_reset(reset),
        .good_frames(rx_good),.bad_frames(rx_bad),.bad_symbols(rx_errors),
        .last_payload(rx_payload),.rx_event(rx_event));

    // Status bits are identical in both projects (grant and request
    // are relabeled according to role, not according to pin direction).
    wire grant=(COORDINATOR!=0)?local_signal:peer;
    wire request=(COORDINATOR!=0)?peer:local_signal;
    assign status={(COORDINATOR!=0), (arb_rejected|phase_rejected),
                   phase_done,rx_event,engine_done,tx_start,forward_run,drive_enable,
                   request,grant,(!arb_idle|engine_busy),pending,phase_fault,
                   (phase_busy|phase_start),ready,!reset};
    assign led={(rx_bad!=0)|phase_fault,(rx_good!=0),(engine_busy|phase_busy|pending),ready};
endmodule
