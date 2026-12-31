`timescale 1ns/1ps
// One permanent arbiter (Z7), but either endpoint may be the sender.
// Z7 side: peer_signal=REQUEST from S7, local_signal=GRANT.
// S7 side: peer_signal=GRANT from Z7, local_signal=REQUEST.
// REQUEST stays high through the entire S7 TX and is dropped only after
// its engine has parked its clock and released DATA/VALID.
module link_arbiter #(
    parameter integer COORDINATOR = 1,
    parameter integer GUARD_CYCLES = 32
)(
    input wire clk, reset, ready, send_cmd,
    input wire peer_signal, // already synchronized to this clock
    input wire tx_done,
    output reg local_signal=0,
    output reg tx_start=0,
    output wire tx_owned, tx_abort, idle,
    output reg pending=0, rejected=0,
    output reg [2:0] state=0
);
    localparam GUARD=3'd0, IDLE=3'd1, LOCAL=3'd2,
               REMOTE=3'd3, WAIT_GRANT=3'd4,
               WAIT_LOW=3'd5, ABORT=3'd6;
    localparam integer CW=(GUARD_CYCLES < 2)?1:$clog2(GUARD_CYCLES);
    localparam integer GUARD_LAST=GUARD_CYCLES-1;
    reg [CW-1:0] timer=0;
    assign idle=(state==IDLE) && !pending;
    // An S7 may transmit only during a live grant, not merely because
    // it previously saw one. Z7 cannot transmit while grant is asserted.
    assign tx_owned=(state==LOCAL) &&
                    ((COORDINATOR!=0) ? !local_signal : (local_signal && peer_signal));
    assign tx_abort=(COORDINATOR==0) && (state==LOCAL) && !peer_signal;
    always @(posedge clk or posedge reset) begin
        if(reset) begin
            state<=GUARD; local_signal<=0; tx_start<=0; pending<=0;
            rejected<=0; timer<=0;
        end else begin
            tx_start<=0;
            // One command latch, not a FIFO. Accept a send while the
            // remote endpoint owns the bus; reject a second pending command.
            if(send_cmd) begin
                if(pending || state==LOCAL || !ready) rejected<=1;
                else begin pending<=1; rejected<=0; end
            end
            case(state)
                GUARD: begin
                    local_signal<=0;
                    if(timer==GUARD_LAST[CW-1:0]) begin
                        timer<=0; state<=IDLE;
                    end else timer<=timer+1'b1;
                end
                IDLE: begin
                    if(COORDINATOR!=0) begin
                        // Peer requests have priority when both are pending.
                        if(ready && peer_signal) begin
                            local_signal<=1; state<=REMOTE;
                        end else if(ready && pending) begin
                            pending<=0; tx_start<=1; state<=LOCAL;
                        end
                    end else if(ready && pending && !peer_signal) begin
                        local_signal<=1; state<=WAIT_GRANT;
                    end
                end
                REMOTE: begin
                    // S7 has released its drivers before lowering REQUEST.
                    if(!peer_signal) begin
                        local_signal<=0; timer<=0; state<=GUARD;
                    end
                end
                WAIT_GRANT: begin
                    if(peer_signal && ready) begin
                        pending<=0; tx_start<=1; state<=LOCAL;
                    end
                end
                LOCAL: begin
                    if((COORDINATOR==0) && !peer_signal) begin
                        // Reset/revocation at Z7. Disable driver immediately
                        // via tx_owned; allow time for burst clock to park.
                        rejected<=1; timer<=0; state<=ABORT;
                    end else if(tx_done) begin
                        if(COORDINATOR!=0) begin timer<=0; state<=GUARD; end
                        else begin local_signal<=0; state<=WAIT_LOW; end
                    end
                end
                WAIT_LOW: if(!peer_signal) begin timer<=0; state<=GUARD; end
                ABORT: begin
                    if(timer==GUARD_LAST[CW-1:0]) begin
                        local_signal<=0; timer<=0; state<=WAIT_LOW;
                    end else timer<=timer+1'b1;
                end
                default: begin
                    local_signal<=0; pending<=0; rejected<=1; timer<=0; state<=GUARD;
                end
            endcase
        end
    end
endmodule
