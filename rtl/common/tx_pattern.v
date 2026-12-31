`timescale 1ns/1ps
// Generate two four-bit symbols every 10 MHz cycle. A packet has 16
// parallel words = 32 symbols. Valid is serialized exactly like data.
module tx_pattern(
    input wire clk, reset, start,
    output reg active = 0, busy = 0,
    output reg [3:0] early = 0, late = 0,
    output reg valid = 0,
    output reg [31:0] packet_count = 0,
    output reg [3:0] word_index = 0
);
    `include "pattern.vh"
    reg [3:0] drain = 0;
    always @(posedge clk) begin
        if (reset) begin
            active <= 0; busy <= 0; early <= 0; late <= 0;
            valid <= 0; packet_count <= 0; word_index <= 0; drain <= 0;
        end else begin
            valid <= 0; early <= 0; late <= 0;
            if (!busy) begin
                if (start) begin
                    busy <= 1; active <= 1; word_index <= 0;
                end
            end else if (active) begin
                valid <= 1;
                early <= pattern_symbol({word_index,1'b0});
                late  <= pattern_symbol({word_index,1'b1});
                if (word_index == 4'd15) begin
                    active <= 0;
                    drain <= 8; // idle gap; allow serializer pipeline to empty
                end else word_index <= word_index + 1'b1;
            end else if (drain != 0) drain <= drain - 1'b1;
            else begin
                busy <= 0;
                packet_count <= packet_count + 1'b1;
            end
        end
    end
endmodule
