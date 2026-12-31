`timescale 1ns/1ps
// Synchronize, require STABLE_CYCLES consecutive samples, emit one pulse
// per debounced press. Default 100,000 cycles = 10 ms at 10 MHz.
module button_pulse #(
    parameter integer STABLE_CYCLES = 100000
)(
    input wire clk, reset, button,
    output reg pulse = 1'b0
);
    (* ASYNC_REG = "TRUE" *) reg [1:0] sync = 2'b00;
    reg stable = 1'b0;
    localparam integer CW = (STABLE_CYCLES < 2) ? 1 : $clog2(STABLE_CYCLES);
    localparam integer STABLE_LAST = STABLE_CYCLES-1;
    reg [CW-1:0] count = 0;
    always @(posedge clk) begin
        if (reset) begin
            sync <= 0; stable <= 0; count <= 0; pulse <= 0;
        end else begin
            sync <= {sync[0],button};
            pulse <= 0;
            if (sync[1] == stable) count <= 0;
            else if (count == STABLE_LAST[CW-1:0]) begin
                stable <= sync[1];
                count <= 0;
                pulse <= sync[1];
            end else count <= count + 1'b1;
        end
    end
endmodule
