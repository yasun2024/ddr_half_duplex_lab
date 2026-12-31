`timescale 1ns/1ps
// clk MUST be the same clock net as MMCME2_ADV.PSCLK.
// A PSEN pulse requests exactly one fine shift. Wait for PSDONE before
// requesting another. Count the completed shifts, not the requests.
module mmcm_phase_ctrl #(
    parameter integer TIMEOUT_CYCLES = 1024
)(
    input wire clk, reset, start, direction,
    input wire [15:0] steps,
    input wire psdone,
    output reg psen = 0, psincdec = 0,
    output reg busy = 0, done = 0, fault = 0,
    output reg signed [31:0] phase_position = 0,
    output reg [15:0] remaining_steps = 0,
    output reg [2:0] state = 0
);
    localparam IDLE=3'd0, ISSUE=3'd1, WAIT_DONE=3'd2,
               CHECK=3'd3, FINISH=3'd4, FAULT=3'd5;
    localparam integer TW = (TIMEOUT_CYCLES < 2) ? 1 : $clog2(TIMEOUT_CYCLES);
    localparam integer TIMEOUT_LAST = TIMEOUT_CYCLES-1;
    reg [TW-1:0] timer = 0;
    always @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            psen <= 0; psincdec <= 0; busy <= 0; done <= 0; fault <= 0;
            phase_position <= 0; remaining_steps <= 0; timer <= 0;
        end else begin
            psen <= 0; done <= 0; // one-cycle pulse defaults
            case (state)
                IDLE: if (start) begin
                    psincdec <= direction;
                    remaining_steps <= steps;
                    busy <= 1;
                    state <= (steps == 0) ? FINISH : ISSUE;
                end
                ISSUE: begin
                    psen <= 1;
                    timer <= 0;
                    state <= WAIT_DONE;
                end
                WAIT_DONE: begin
                    if (psdone) begin
                        remaining_steps <= remaining_steps - 1'b1;
                        if (psincdec) phase_position <= phase_position + 32'sd1;
                        else          phase_position <= phase_position - 32'sd1;
                        state <= CHECK;
                    end else if (timer == TIMEOUT_LAST[TW-1:0]) begin
                        fault <= 1; busy <= 0; state <= FAULT;
                    end else timer <= timer + 1'b1;
                end
                CHECK: state <= (remaining_steps == 0) ? FINISH : ISSUE;
                FINISH: begin
                    busy <= 0; done <= 1; state <= IDLE;
                end
                FAULT: begin
                    // A late PSDONE could mean the position is unknown.
                    // Recovery requires resetting BOTH the MMCM and controller.
                    fault <= 1; busy <= 0;
                end
                default: begin fault <= 1; busy <= 0; state <= FAULT; end
            endcase
        end
    end
endmodule
