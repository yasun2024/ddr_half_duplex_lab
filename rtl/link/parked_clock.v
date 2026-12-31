`timescale 1ns/1ps
// Active sender clocks 1/0. Inactive sender clocks 1/1, holding its
// dedicated clock pin high. Synchronize the level into the shifted
// clock domain so start/stop cannot generate combinational runt pulses.
module parked_clock(
    input wire clk_shifted,reset,run_request,
    output wire pin
);
    (* ASYNC_REG="TRUE" *) reg [1:0] run_sync=0;
    always @(posedge clk_shifted or posedge reset)
        if(reset) run_sync<=0;
        else run_sync<={run_sync[0],run_request};
    wire q;
    ODDR #(.DDR_CLK_EDGE("SAME_EDGE"),.INIT(1'b1),.SRTYPE("ASYNC"))
        u_oddr(.C(clk_shifted),.CE(1'b1),.D1(1'b1),.D2(!run_sync[1]),
               .R(1'b0),.S(reset),.Q(q));
    OBUF u_obuf(.I(q),.O(pin));
endmodule
