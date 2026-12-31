`timescale 1ns/1ps
// Portable RTL test: actual arbiters AND burst engines, unrelated clocks.
// Test both directions, simultaneous requests, and grant revocation.
module tb_duplex_control;
    reg zclk=0,sclk=0;
    always #50 zclk=~zclk;
    always #50.13 sclk=~sclk;
    reg zreset=1,sreset=1,zsend=0,ssend=0;
    wire grant,request;
    reg [1:0] request_sync=0,grant_sync=0;
    always @(posedge zclk or posedge zreset)
        if(zreset) request_sync<=0; else request_sync<={request_sync[0],request};
    always @(posedge sclk or posedge sreset)
        if(sreset) grant_sync<=0; else grant_sync<={grant_sync[0],grant};
    wire zstart,sstart,zown,sown,zabort,sabort,zdone,sdone,zidle,sidle;
    wire zengine_oe,sengine_oe,zrun,srun,zvalid,svalid;
    wire [31:0] zsent,ssent;
    wire [3:0] ze,zl,se,sl;
    wire zdrive=zengine_oe&&zown&&!zreset;
    wire sdrive=sengine_oe&&sown&&grant&&!sreset;
    link_arbiter #(.COORDINATOR(1)) za(
        .clk(zclk),.reset(zreset),.ready(1'b1),.send_cmd(zsend),
        .peer_signal(request_sync[1]),.tx_done(zdone),
        .local_signal(grant),.tx_start(zstart),.tx_owned(zown),.tx_abort(zabort),
        .idle(zidle),.pending(),.rejected(),.state());
    link_arbiter #(.COORDINATOR(0)) sa(
        .clk(sclk),.reset(sreset),.ready(1'b1),.send_cmd(ssend),
        .peer_signal(grant_sync[1]),.tx_done(sdone),
        .local_signal(request),.tx_start(sstart),.tx_owned(sown),.tx_abort(sabort),
        .idle(sidle),.pending(),.rejected(),.state());
    burst_tx ztx(.clk(zclk),.reset(zreset),.start(zstart),.abort(zabort),
        .oe(zengine_oe),.clock_run(zrun),.busy(),.done(zdone),.tx_packets(zsent),
        .early(ze),.late(zl),.word_valid(zvalid),.state());
    burst_tx stx(.clk(sclk),.reset(sreset),.start(sstart),.abort(sabort),
        .oe(sengine_oe),.clock_run(srun),.busy(),.done(sdone),.tx_packets(ssent),
        .early(se),.late(sl),.word_valid(svalid),.state());
    integer zwords=0,swords=0;
    always @(negedge zclk) begin
        if(zreset) zwords=0;
        else if(zvalid) begin
            if(!zdrive || !zrun) $fatal(1,"Z7 payload without ownership");
            zwords=zwords+1;
        end
    end
    always @(negedge sclk) begin
        if(sreset) swords=0;
        // An explicitly revoked grant may abort one active word.
        else if(svalid && grant) begin
            if(!sdrive || !srun) $fatal(1,"S7 payload without ownership");
            swords=swords+1;
        end
    end
    always @(zdrive or sdrive) if(zdrive && sdrive) $fatal(1,"BUS CONTENTION");
    task pulse_z;
        begin @(negedge zclk); zsend=1; @(negedge zclk); zsend=0; end
    endtask
    task pulse_s;
        begin @(negedge sclk); ssend=1; @(negedge sclk); ssend=0; end
    endtask
    initial begin
        repeat(5) @(negedge zclk); zreset=0;
        repeat(3) @(negedge sclk); sreset=0;
        wait(zidle && sidle);
        pulse_z; wait(zsent==1); wait(zidle && sidle);
        if(zwords!=16 || grant || request || zdrive || sdrive) $fatal(1,"Z7 first packet failed");
        pulse_s; wait(ssent==1); wait(zidle && sidle);
        if(swords!=16 || grant || request || zdrive || sdrive) $fatal(1,"S7 first packet failed");
        // Simultaneous button commands may resolve in either order because
        // the synchronizers have latency; both must eventually complete.
        fork pulse_z; pulse_s; join
        wait(zsent==2 && ssent==2); wait(zidle && sidle);
        if(zwords!=32 || swords!=32) $fatal(1,"Concurrent requests lost");
        // Revoke a live grant by resetting the coordinator. S7 must release
        // and abort, not count the truncated packet. Z7 can later send.
        pulse_s; wait(sdrive); repeat(5) @(negedge sclk);
        zreset=1; repeat(5) @(negedge zclk); zreset=0;
        wait(zidle && sidle);
        if(ssent!=2 || sdrive || grant || request) $fatal(1,"Grant revocation failed");
        pulse_z; wait(zsent==1); wait(zidle && sidle);
        if(zwords!=16 || zdrive || sdrive) $fatal(1,"Recovery failed");
        // Reset the S7 while it owns a grant. It must drop REQUEST and
        // release OE, allowing the coordinator to recover without waiting
        // for a completion pulse that can no longer arrive.
        pulse_s; wait(sdrive); repeat(5) @(negedge sclk);
        sreset=1; repeat(5) @(negedge sclk); sreset=0;
        wait(zidle && sidle);
        if(ssent!=0 || sdrive || grant || request) $fatal(1,"S7 reset recovery failed");
        pulse_s; wait(ssent==1); wait(zidle && sidle);
        if(swords!=16 || zdrive || sdrive) $fatal(1,"S7 retry failed");
        $display("PASS tb_duplex_control");
        $finish;
    end
    initial begin #2000000; $fatal(1,"duplex control timeout"); end
endmodule
