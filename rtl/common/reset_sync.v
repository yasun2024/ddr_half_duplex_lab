`timescale 1ns/1ps
// Assert immediately even when clk is stopped; release only after
// three rising edges. Each clock domain needs its own instance.
module reset_sync(input wire clk, input wire async_reset, output wire reset);
    (* ASYNC_REG = "TRUE" *) reg [2:0] pipe = 3'b111;
    always @(posedge clk or posedge async_reset)
        if (async_reset) pipe <= 3'b111;
        else             pipe <= {pipe[1:0], 1'b0};
    assign reset = pipe[2];
endmodule
