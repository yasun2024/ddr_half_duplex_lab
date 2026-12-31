`timescale 1ns/1ps
module tb_tx_pattern;
    reg clk=0; always #50 clk=~clk;
    reg reset=1,start=0;
    wire active,busy,valid;
    wire [3:0] early,late,word_index;
    wire [31:0] packets;
    integer valid_words=0;
    reg [7:0] expected;
    tx_pattern dut(.clk(clk),.reset(reset),.start(start),.active(active),
        .busy(busy),.early(early),.late(late),.valid(valid),
        .packet_count(packets),.word_index(word_index));
    always @(negedge clk) begin
        if(reset) valid_words=0;
        else if(valid) begin
            case(valid_words % 4)
                0: expected=8'h1E;
                1: expected=8'h2D;
                2: expected=8'h4B;
                3: expected=8'h87;
            endcase
            if({early,late} !== expected) $fatal(1,"Wrong TX word %0d",valid_words);
            valid_words=valid_words+1;
        end
    end
    task trigger;
        begin
            @(negedge clk); start=1;
            @(negedge clk); start=0;
        end
    endtask
    initial begin
        repeat(3) @(negedge clk); reset=0;
        trigger;
        wait(busy);
        // A second start during this packet must not create another one.
        repeat(4) @(negedge clk);
        trigger;
        wait(!busy);
        repeat(3) @(negedge clk);
        if(valid_words!=16 || packets!==1 || valid) $fatal(1,"Single packet/drain failed");
        trigger;
        wait(busy); wait(!busy);
        repeat(3) @(negedge clk);
        if(valid_words!=32 || packets!==2 || valid) $fatal(1,"Second packet failed");
        $display("PASS tb_tx_pattern");
        $finish;
    end
    initial begin #100000; $fatal(1,"tb_tx_pattern timeout"); end
endmodule
