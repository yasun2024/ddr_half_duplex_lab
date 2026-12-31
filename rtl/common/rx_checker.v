`timescale 1ns/1ps
// Independent serial-symbol checker, processing the rising-edge sample
// followed by the falling-edge sample. A frame begins on VALID=1 after
// idle and finishes on VALID=0. It may start on either edge.
// Exactly 32 symbols and no data mismatch are required for a good frame.
module rx_checker(
    input wire clk, reset, clear,
    input wire [3:0] rise_data, fall_data,
    input wire rise_valid, fall_valid,
    output reg in_frame = 0,
    output reg [5:0] symbol_count = 0,
    output reg [31:0] good_frames = 0, bad_frames = 0, bad_symbols = 0,
    output reg mismatch_pulse = 0, frame_end = 0,
    output reg frame_error = 0
);
    `include "pattern.vh"
    reg n_in_frame, n_frame_error, n_mismatch, n_end;
    reg [5:0] n_count;
    reg [31:0] n_good, n_bad, n_bad_symbols;
    reg v;
    reg [3:0] d;
    integer i;
    // Compute the next state twice, then commit it on one posedge.
    // Blocking assignments intentionally carry information from rise
    // to fall within this combinational block.
    always @* begin
        n_in_frame = in_frame; n_frame_error = frame_error;
        n_count = symbol_count;
        n_good = good_frames; n_bad = bad_frames; n_bad_symbols = bad_symbols;
        n_mismatch = 0; n_end = 0;
        for (i=0;i<2;i=i+1) begin
            v = (i==0) ? rise_valid : fall_valid;
            d = (i==0) ? rise_data : fall_data;
            if (v) begin
                if (!n_in_frame) begin
                    n_in_frame = 1; n_frame_error = 0; n_count = 0;
                end
                if (n_count >= 6'd32 || d != pattern_symbol(n_count[4:0])) begin
                    n_frame_error = 1;
                    n_mismatch = 1;
                    n_bad_symbols = n_bad_symbols + 1'b1;
                end
                if (n_count != 6'd63) n_count = n_count + 1'b1;
            end else if (n_in_frame) begin
                n_end = 1;
                if (n_frame_error || n_count != 6'd32) n_bad = n_bad + 1'b1;
                else n_good = n_good + 1'b1;
                n_in_frame = 0; n_count = 0; n_frame_error = 0;
            end
        end
    end
    always @(posedge clk) begin
        if (reset || clear) begin
            in_frame <= 0; symbol_count <= 0; frame_error <= 0;
            good_frames <= 0; bad_frames <= 0; bad_symbols <= 0;
            mismatch_pulse <= 0; frame_end <= 0;
        end else begin
            in_frame <= n_in_frame; symbol_count <= n_count; frame_error <= n_frame_error;
            good_frames <= n_good; bad_frames <= n_bad; bad_symbols <= n_bad_symbols;
            mismatch_pulse <= n_mismatch; frame_end <= n_end;
        end
    end
endmodule
