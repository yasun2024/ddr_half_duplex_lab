`timescale 1ns/1ps
// Incoming clock can be completely stopped between transactions.
// Latch a coherent result in the incoming domain on frame_end; the
// bundle remains constant for the inter-frame gap. Transfer it to the
// local always-running debug clock via a synchronized toggle. There is
// NO FIFO and no assumption that the two oscillators are phase locked.
module rx_monitor(
    input wire rx_clk,rx_reset,
    input wire [3:0] rise_data,fall_data,
    input wire rise_valid,fall_valid,
    input wire local_clk,local_reset,
    output reg [31:0] good_frames=0,bad_frames=0,bad_symbols=0,
    output reg [127:0] last_payload=0,
    output reg rx_event=0
);
    wire in_frame,frame_end;
    wire [31:0] rx_good,rx_bad,rx_errors;
    rx_checker u_checker(
        .clk(rx_clk),.reset(rx_reset),.clear(1'b0),
        .rise_data(rise_data),.fall_data(fall_data),
        .rise_valid(rise_valid),.fall_valid(fall_valid),
        .in_frame(in_frame),.symbol_count(),.good_frames(rx_good),
        .bad_frames(rx_bad),.bad_symbols(rx_errors),.mismatch_pulse(),
        .frame_end(frame_end),.frame_error());
    reg [127:0] trace=0;
    wire [127:0] trace_base=in_frame ? trace : 128'b0;
    reg [223:0] snapshot=0;
    reg snapshot_toggle=0;
    always @(posedge rx_clk or posedge rx_reset) begin
        if(rx_reset) begin
            trace<=0; snapshot<=0; snapshot_toggle<=0;
        end else begin
            // The packet can start on either clock edge.
            case({rise_valid,fall_valid})
                2'b11: trace<={trace_base[119:0],rise_data,fall_data};
                2'b10: trace<={trace_base[123:0],rise_data};
                2'b01: trace<={trace_base[123:0],fall_data};
                default: ;
            endcase
            // frame_end is registered by rx_checker. On this next edge
            // its counters and final trace contain the completed frame.
            if(frame_end) begin
                snapshot<={rx_good,rx_bad,rx_errors,trace};
                snapshot_toggle<=~snapshot_toggle;
            end
        end
    end
    // The data bundle is stable many local cycles per transaction.
    // Two stages for the bundle and three for the toggle ensure the
    // destination consumes a stable snapshot, not a live binary count.
    (* ASYNC_REG="TRUE" *) reg [223:0] snap_meta=0,snap_sync=0;
    (* ASYNC_REG="TRUE" *) reg [2:0] toggle_sync=0;
    reg toggle_seen=0;
    always @(posedge local_clk or posedge local_reset) begin
        if(local_reset) begin
            snap_meta<=0; snap_sync<=0; toggle_sync<=0; toggle_seen<=0;
            good_frames<=0; bad_frames<=0; bad_symbols<=0; last_payload<=0;
            rx_event<=0;
        end else begin
            snap_meta<=snapshot; snap_sync<=snap_meta;
            toggle_sync<={toggle_sync[1:0],snapshot_toggle};
            rx_event<=0;
            if(toggle_sync[2]!=toggle_seen) begin
                {good_frames,bad_frames,bad_symbols,last_payload}<=snap_sync;
                toggle_seen<=toggle_sync[2]; rx_event<=1;
            end
        end
    end
endmodule
