`timescale 1ns/1ps
module tb_phase_ctrl;
    reg clk=0; always #5 clk=~clk;
    reg reset=1, start=0, direction=1, psdone=0, suppress_done=0;
    reg [15:0] steps=0;
    wire psen, psincdec, busy, done, fault;
    wire signed [31:0] position;
    wire [15:0] remaining;
    wire [2:0] state;
    integer requests=0, countdown=0;
    reg outstanding=0;
    mmcm_phase_ctrl #(.TIMEOUT_CYCLES(32)) dut(
        .clk(clk),.reset(reset),.start(start),.direction(direction),.steps(steps),
        .psdone(psdone),.psen(psen),.psincdec(psincdec),.busy(busy),.done(done),
        .fault(fault),.phase_position(position),.remaining_steps(remaining),.state(state));
    // A mock MMCM: answer each PSEN with PSDONE twelve cycles later.
    // Reject overlapping requests to check the handshake, not just the end count.
    always @(posedge clk) begin
        psdone <= 0;
        if (reset) begin
            requests <= 0; countdown <= 0; outstanding <= 0;
        end else if (psen) begin
            if (outstanding) $fatal(1,"Overlapping PSEN requests");
            requests <= requests + 1;
            outstanding <= 1;
            countdown <= 12;
        end else if (outstanding && !suppress_done) begin
            if (countdown == 1) begin
                psdone <= 1; outstanding <= 0;
            end else countdown <= countdown - 1;
        end
    end
    task issue;
        input dir;
        input [15:0] n;
        begin
            @(negedge clk); direction=dir; steps=n; start=1;
            @(negedge clk); start=0;
        end
    endtask
    initial begin
        repeat(4) @(negedge clk); reset=0;
        issue(1,3); wait(done); @(negedge clk);
        if (position !== 32'sd3 || requests != 3 || remaining != 0 || busy)
            $fatal(1,"+3 failed");
        issue(0,2); wait(done); @(negedge clk);
        if (position !== 32'sd1 || requests != 5) $fatal(1,"-2 failed");
        issue(1,0); wait(done); @(negedge clk);
        if (position !== 32'sd1 || requests != 5) $fatal(1,"zero steps failed");
        suppress_done=1; issue(1,1);
        wait(fault); @(negedge clk);
        if (busy || position !== 32'sd1) $fatal(1,"timeout failed");
        reset=1; repeat(3) @(negedge clk); reset=0; suppress_done=0;
        issue(0,1); wait(done); @(negedge clk);
        if (position !== -32'sd1 || requests != 1 || fault) $fatal(1,"reset recovery failed");
        $display("PASS tb_phase_ctrl");
        $finish;
    end
    initial begin #100000; $fatal(1,"tb_phase_ctrl timeout"); end
endmodule
