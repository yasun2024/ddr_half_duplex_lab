`timescale 1ns/1ps
// Integrated Vivado/UNISIM test with actual MMCME2_ADV, OSERDESE2,
// IOBUF, ODDR and IDDR. No VIO/ILA IP required to simulate cores.
module tb_duplex_link;
    reg zosc=0,sosc=0;
    always #4 zosc=~zosc;
    always #41.667 sosc=~sosc;
    reg [3:0] zbtn=0,sbtn=0;
    reg zsend=0,ssend=0,zplus=0,zminus=0,splus=0,sminus=0;
    wire zclock,sclock,grant,request,zdbg,sdbg;
    wire [15:0] zs,ss;
    wire [31:0] zsent,ssent,zgood,sgood,zbad,sbad,zerr,serr;
    wire [127:0] zpayload,spayload;
    wire signed [31:0] zphase,sphase;
    tri0 [3:0] shared_data;
    tri0 shared_valid;
    localparam [127:0] EXPECTED=128'h1E2D4B871E2D4B871E2D4B871E2D4B87;
    link_endpoint #(.COORDINATOR(1),.DEBOUNCE_CYCLES(4)) z7(
        .osc_pin(zosc),.btn(zbtn),.cmd_send(zsend),.cmd_plus(zplus),.cmd_minus(zminus),
        .cmd_steps(16'd56),.peer_clock(sclock),.peer_signal(request),
        .own_clock(zclock),.local_signal(grant),.data(shared_data),.valid(shared_valid),
        .led(),.debug_clk(zdbg),.status(zs),.arbitration_state(),.tx_state(),.phase_state(),
        .psen(),.psdone(),.psincdec(),.phase_position(zphase),.remaining_steps(),
        .tx_word(),.word_valid(),.tx_packets(zsent),.rx_good(zgood),.rx_bad(zbad),
        .rx_errors(zerr),.rx_payload(zpayload),.rx_event());
    link_endpoint #(.COORDINATOR(0),.INPUT_PERIOD(83.333),.MULT(60.0),
      .SERIAL_DIV(36.0),.WORD_DIV(72),.CENTER_STEPS(16'd1008),
      .BUTTON_STEPS(16'd40),.DEBOUNCE_CYCLES(4)) s7(
        .osc_pin(sosc),.btn(sbtn),.cmd_send(ssend),.cmd_plus(splus),.cmd_minus(sminus),
        .cmd_steps(16'd40),.peer_clock(zclock),.peer_signal(grant),
        .own_clock(sclock),.local_signal(request),.data(shared_data),.valid(shared_valid),
        .led(),.debug_clk(sdbg),.status(ss),.arbitration_state(),.tx_state(),.phase_state(),
        .psen(),.psdone(),.psincdec(),.phase_position(sphase),.remaining_steps(),
        .tx_word(),.word_valid(),.tx_packets(ssent),.rx_good(sgood),.rx_bad(sbad),
        .rx_errors(serr),.rx_payload(spayload),.rx_event());
    always @(zs[8] or ss[8])
        if(zs[8] && ss[8]) $fatal(1,"Both endpoints drive at once");
    // Check that the other clock is held high when an endpoint drives.
    always @(negedge sclock) if(zs[8]) $fatal(1,"S7 clock toggled during Z7 TX");
    always @(negedge zclock) if(ss[8]) $fatal(1,"Z7 clock toggled during S7 TX");
    task send_z;
        begin @(negedge zdbg);zsend=1;@(negedge zdbg);zsend=0;end
    endtask
    task send_s;
        begin @(negedge sdbg);ssend=1;@(negedge sdbg);ssend=0;end
    endtask
    task all_idle;
        begin
            wait(zs[1] && ss[1] && !zs[5] && !ss[5] && !zs[2] && !ss[2]);
            repeat(8) @(negedge zdbg);
            if(zclock!==1'b1 || sclock!==1'b1 || zs[8] || ss[8])
                $fatal(1,"Clock park or driver release failed");
        end
    endtask
    initial begin
        all_idle;
        if(zphase!==1400 || sphase!==1008) $fatal(1,"Startup phase failed");
        send_z;
        wait(zsent==1);all_idle;
        if(sgood!==1 || sbad!==0 || spayload!==EXPECTED) $fatal(1,"Z7 -> S7 failed");
        send_s;
        wait(ssent==1);all_idle;
        if(zgood!==1 || zbad!==0 || zpayload!==EXPECTED) $fatal(1,"S7 -> Z7 failed");
        fork send_z;send_s;join
        wait(zsent==2 && ssent==2);all_idle;
        if(zgood!==2 || sgood!==2 || zbad!==0 || sbad!==0) $fatal(1,"Concurrent commands failed");
        @(negedge zdbg); zplus=1; @(negedge zdbg);zplus=0;
        wait(zs[2]);wait(!zs[2]);all_idle;
        if(zphase!==1456) $fatal(1,"Z7 phase command failed");
        @(negedge sdbg); sminus=1; @(negedge sdbg);sminus=0;
        wait(ss[2]);wait(!ss[2]);all_idle;
        if(sphase!==968) $fatal(1,"S7 phase command failed");
        fork send_z;send_s;join
        wait(zsent==3 && ssent==3);all_idle;
        if(zgood!==3 || sgood!==3 || zbad!==0 || sbad!==0 || zerr!==0 || serr!==0)
            $fatal(1,"Shifted link failed");
        $display("PASS tb_duplex_link");
        $finish;
    end
    initial begin #30000000; $fatal(1,"Integrated UNISIM timeout");end
endmodule
