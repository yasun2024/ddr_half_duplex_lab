`timescale 1ns/1ps
// Same architecture on both boards; only PLL parameters differ.
// Z7: 125 MHz * 8 = 1000 MHz VCO; /50 and /100.
// S7:  12 MHz *60 =  720 MHz VCO; /36 and /72.
module link_clocking #(
    parameter real INPUT_PERIOD = 8.0,
    parameter real MULT = 8.0,
    parameter real SERIAL_DIV = 50.0,
    parameter integer WORD_DIV = 100
)(
    input wire osc_pin, reset_button,
    input wire psen, psincdec,
    output wire clk_word, clk_serial, clk_forward, psdone,
    output wire locked, mmcm_reset
);
    wire osc_in, osc;
    IBUF u_ibuf(.I(osc_pin),.O(osc_in));
    BUFG u_osc_buf(.I(osc_in),.O(osc));
    // Oscillator remains available before and during an MMCM reset.
    (* ASYNC_REG="TRUE" *) reg [1:0] btn_sync=0,lock_sync=0;
    reg [7:0] reset_hold=0;
    reg seen_lock=0;
    always @(posedge osc) begin
        btn_sync <= {btn_sync[0],reset_button};
        lock_sync <= {lock_sync[0],locked};
        if (btn_sync[1] || (seen_lock && !lock_sync[1])) begin
            reset_hold <= 0; seen_lock <= 0;
        end else if (!(&reset_hold)) reset_hold <= reset_hold + 1'b1;
        else if (lock_sync[1]) seen_lock <= 1;
    end
    assign mmcm_reset = !(&reset_hold);
    wire fb_raw,fb,serial_raw,word_raw,forward_raw;
    BUFG u_fb(.I(fb_raw),.O(fb));
    BUFG u_serial(.I(serial_raw),.O(clk_serial));
    BUFG u_word(.I(word_raw),.O(clk_word));
    BUFG u_forward(.I(forward_raw),.O(clk_forward));
    MMCME2_ADV #(
        .BANDWIDTH("OPTIMIZED"), .CLKIN1_PERIOD(INPUT_PERIOD),
        .DIVCLK_DIVIDE(1), .CLKFBOUT_MULT_F(MULT),
        .CLKFBOUT_PHASE(0.0), .CLKFBOUT_USE_FINE_PS("FALSE"),
        .CLKOUT0_DIVIDE_F(SERIAL_DIV), .CLKOUT0_PHASE(0.0),
        .CLKOUT0_DUTY_CYCLE(0.5), .CLKOUT0_USE_FINE_PS("FALSE"),
        .CLKOUT1_DIVIDE(WORD_DIV), .CLKOUT1_PHASE(0.0),
        .CLKOUT1_DUTY_CYCLE(0.5), .CLKOUT1_USE_FINE_PS("FALSE"),
        .CLKOUT2_DIVIDE(WORD_DIV), .CLKOUT2_PHASE(0.0),
        .CLKOUT2_DUTY_CYCLE(0.5), .CLKOUT2_USE_FINE_PS("TRUE"),
        .COMPENSATION("ZHOLD"), .STARTUP_WAIT("FALSE")
    ) u_mmcm (
        .CLKIN1(osc),.CLKIN2(1'b0),.CLKINSEL(1'b1),
        .CLKFBIN(fb),.CLKFBOUT(fb_raw),.CLKFBOUTB(),
        .CLKOUT0(serial_raw),.CLKOUT0B(),.CLKOUT1(word_raw),.CLKOUT1B(),
        .CLKOUT2(forward_raw),.CLKOUT2B(),.CLKOUT3(),.CLKOUT3B(),
        .CLKOUT4(),.CLKOUT5(),.CLKOUT6(),.LOCKED(locked),
        .RST(mmcm_reset),.PWRDWN(1'b0),.PSCLK(clk_word),.PSEN(psen),
        .PSINCDEC(psincdec),.PSDONE(psdone),.DCLK(1'b0),.DADDR(7'b0),
        .DI(16'b0),.DEN(1'b0),.DWE(1'b0),.DO(),.DRDY(),
        .CLKINSTOPPED(),.CLKFBSTOPPED()
    );
endmodule
