`timescale 1ns/1ps
module tb_rx_checker;
    reg clk=0; always #50 clk=~clk;
    reg reset=1,clear=0,rv=0,fv=0;
    reg [3:0] rd=0,fd=0;
    wire [31:0] good,bad,errors;
    wire [5:0] count;
    wire active,mismatch,frame_end,frame_error;
    rx_checker dut(.clk(clk),.reset(reset),.clear(clear),
        .rise_data(rd),.fall_data(fd),.rise_valid(rv),.fall_valid(fv),
        .in_frame(active),.symbol_count(count),.good_frames(good),
        .bad_frames(bad),.bad_symbols(errors),.mismatch_pulse(mismatch),
        .frame_end(frame_end),.frame_error(frame_error));
    // Independent literal expected sequence (not DUT pattern function).
    function [3:0] sym;
        input integer n;
        reg [31:0] seq;
        begin
            seq=32'h1E2D4B87;
            sym=seq[31-4*(n%8) -: 4];
        end
    endfunction
    // Drive samples halfway before the checking edge, not on that edge.
    task pair;
        input a; input [3:0] x; input b; input [3:0] y;
        begin @(negedge clk); rv=a; rd=x; fv=b; fd=y; end
    endtask
    task send_frame;
        input integer length;
        input integer odd_start;
        input integer corrupt_at;
        integer n;
        reg a,b; reg [3:0] x,y;
        begin
            n=-odd_start;
            while(n<length) begin
                a=(n>=0 && n<length); b=(n+1>=0 && n+1<length);
                x=a?sym(n):0; y=b?sym(n+1):0;
                if(a && n==corrupt_at) x=x^4'h1;
                if(b && n+1==corrupt_at) y=y^4'h1;
                pair(a,x,b,y);
                n=n+2;
            end
            pair(0,0,0,0);
            repeat(2) @(negedge clk);
        end
    endtask
    initial begin
        repeat(3) @(negedge clk); reset=0;
        send_frame(32,0,-99);
        if(good!==1 || bad!==0 || errors!==0) $fatal(1,"Even frame failed");
        send_frame(32,1,-99);
        if(good!==2 || bad!==0 || errors!==0) $fatal(1,"Odd frame failed");
        send_frame(32,1,7);
        if(good!==2 || bad!==1 || errors!==1) $fatal(1,"Corruption failed");
        send_frame(31,0,-99);
        if(good!==2 || bad!==2 || errors!==1) $fatal(1,"Short frame failed");
        send_frame(33,1,-99);
        if(good!==2 || bad!==3 || errors!==2) $fatal(1,"Long frame failed");
        clear=1; @(negedge clk); clear=0;
        if(good!==0 || bad!==0 || errors!==0 || active) $fatal(1,"Clear failed");
        $display("PASS tb_rx_checker");
        $finish;
    end
    initial begin #100000; $fatal(1,"tb_rx_checker timeout"); end
endmodule
