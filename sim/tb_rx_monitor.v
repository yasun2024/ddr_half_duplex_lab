`timescale 1ns/1ps
// Portable test for receiving-domain snapshot to always-running local debug.
// RX capture clock is stopped HIGH after each packet.
module tb_rx_monitor;
    reg local_clk=0;
    always #50.13 local_clk=~local_clk;
    reg rx_clk=1,run=0;
    always #50 if(run) rx_clk=~rx_clk; else rx_clk=1;
    reg rx_reset=1,local_reset=1,rv=0,fv=0;
    reg [3:0] rd=0,fd=0;
    wire [31:0] good,bad,errors;
    wire [127:0] payload;
    wire event_pulse;
    rx_monitor dut(.rx_clk(rx_clk),.rx_reset(rx_reset),.rise_data(rd),
        .fall_data(fd),.rise_valid(rv),.fall_valid(fv),.local_clk(local_clk),
        .local_reset(local_reset),.good_frames(good),.bad_frames(bad),
        .bad_symbols(errors),.last_payload(payload),.rx_event(event_pulse));
    localparam [127:0] EXPECTED=128'h1E2D4B871E2D4B871E2D4B871E2D4B87;
    integer events=0;
    always @(posedge local_clk) if(event_pulse) events<=events+1;
    task pair;
        input a; input [3:0] x; input b; input [3:0] y;
        begin @(negedge rx_clk); rv=a;rd=x;fv=b;fd=y;end
    endtask
    task packet;
        input corrupt;
        integer n;
        reg [7:0] word_data;
        begin
            run=1; repeat(8) @(negedge rx_clk);
            for(n=0;n<16;n=n+1) begin
                word_data=EXPECTED[127-n*8 -: 8];
                if(corrupt && n==5) word_data=word_data^8'h10;
                pair(1,word_data[7:4],1,word_data[3:0]);
            end
            pair(0,0,0,0);
            repeat(10) @(posedge rx_clk);
            #1 run=0;
            repeat(10) @(posedge local_clk);
        end
    endtask
    initial begin
        run=1;
        repeat(5) @(negedge rx_clk); rx_reset=0; local_reset=0;
        #1 run=0;
        packet(0);
        if(good!==1 || bad!==0 || errors!==0 || payload!==EXPECTED || events!=1)
            $fatal(1,"Snapshot good packet failed");
        packet(1);
        if(good!==1 || bad!==1 || errors!==1 || events!=2)
            $fatal(1,"Snapshot corrupt packet failed");
        repeat(20) @(posedge local_clk);
        if(rx_clk!==1 || good!==1 || bad!==1 || events!=2)
            $fatal(1,"Snapshot did not remain readable with RX stopped");
        $display("PASS tb_rx_monitor");
        $finish;
    end
    initial begin #100000; $fatal(1,"monitor timeout");end
endmodule
