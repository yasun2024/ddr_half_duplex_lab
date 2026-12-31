`timescale 1ns/1ps
// When not transmitting, clock_run=0 and OE=0.
// A complete transaction has preamble, payload, trailer, park and release.
module burst_tx #(
    parameter integer PREAMBLE=16,
    parameter integer TRAILER=16,
    parameter integer PARK_CYCLES=8
)(
    input wire clk,reset,start,abort,
    output reg oe=0, clock_run=0, busy=0, done=0,
    output reg [31:0] tx_packets=0,
    output wire [3:0] early,late,
    output wire word_valid,
    output reg [2:0] state=0
);
    localparam IDLE=3'd0, PRE=3'd1, WAIT_BUSY=3'd2, PAYLOAD=3'd3,
               TAIL=3'd4, PARK=3'd5;
    reg [7:0] timer=0;
    reg pattern_start=0;
    wire pattern_busy;
    // The original fixed-pattern generator is unchanged.
    tx_pattern u_pattern(
        .clk(clk),.reset(reset|abort),.start(pattern_start),
        .active(),.busy(pattern_busy),.early(early),.late(late),
        .valid(word_valid),.packet_count(),.word_index());
    always @(posedge clk or posedge reset) begin
        if(reset) begin
            oe<=0; clock_run<=0; busy<=0; done<=0; state<=IDLE;
            timer<=0; pattern_start<=0; tx_packets<=0;
        end else begin
            done<=0; pattern_start<=0;
            if(abort) begin
                oe<=0; clock_run<=0; busy<=0; state<=IDLE; timer<=0;
            end else case(state)
                IDLE: if(start) begin
                    busy<=1; oe<=1; clock_run<=1; timer<=PREAMBLE[7:0]; state<=PRE;
                end
                PRE: if(timer==0) begin
                    pattern_start<=1; state<=WAIT_BUSY;
                end else timer<=timer-1'b1;
                WAIT_BUSY: if(pattern_busy) state<=PAYLOAD;
                PAYLOAD: if(!pattern_busy) begin
                    timer<=TRAILER[7:0]; state<=TAIL;
                end
                TAIL: if(timer==0) begin
                    clock_run<=0; timer<=PARK_CYCLES[7:0]; state<=PARK;
                end else timer<=timer-1'b1;
                PARK: if(timer==0) begin
                    oe<=0; busy<=0; done<=1; tx_packets<=tx_packets+1'b1;
                    state<=IDLE;
                end else timer<=timer-1'b1;
                default: begin oe<=0; clock_run<=0; busy<=0; state<=IDLE; end
            endcase
        end
    end
endmodule
