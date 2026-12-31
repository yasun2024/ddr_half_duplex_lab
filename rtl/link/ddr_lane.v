`timescale 1ns/1ps
// Bidirectional SelectIO lane. The OSERDES tristate path is used in BUF
// mode: T1=1 releases the pad, T1=0 drives it. Receive clock belongs
// to the other FPGA; transmit clocks belong to this FPGA.
module ddr_lane(
    input wire tx_serial,tx_word,tx_reset,drive_enable,
    input wire first_bit,second_bit,
    input wire rx_clk,rx_reset,
    inout wire pad,
    output wire rise,fall
);
    wire oq,tq,pin_in;
    OSERDESE2 #(
        .DATA_RATE_OQ("SDR"),.DATA_WIDTH(2),
        .DATA_RATE_TQ("BUF"),.TRISTATE_WIDTH(1),.SERDES_MODE("MASTER"),
        .INIT_OQ(1'b0),.SRVAL_OQ(1'b0),
        .INIT_TQ(1'b1),.SRVAL_TQ(1'b1)
    ) u_serdes(
        .CLK(tx_serial),.CLKDIV(tx_word),.RST(tx_reset),.OCE(1'b1),
        .D1(first_bit),.D2(second_bit),.D3(1'b0),.D4(1'b0),
        .D5(1'b0),.D6(1'b0),.D7(1'b0),.D8(1'b0),
        .T1(!drive_enable),.T2(1'b1),.T3(1'b1),.T4(1'b1),
        .TCE(1'b1),.TBYTEIN(1'b0),.SHIFTIN1(1'b0),.SHIFTIN2(1'b0),
        .OQ(oq),.TQ(tq),.OFB(),.TFB(),.TBYTEOUT(),.SHIFTOUT1(),.SHIFTOUT2()
    );
    IOBUF u_iobuf(.I(oq),.T(tq),.O(pin_in),.IO(pad));
    IDDR #(.DDR_CLK_EDGE("SAME_EDGE_PIPELINED"),.INIT_Q1(1'b0),
           .INIT_Q2(1'b0),.SRTYPE("SYNC"))
        u_iddr(.C(rx_clk),.CE(1'b1),.D(pin_in),.Q1(rise),.Q2(fall),
               .R(rx_reset),.S(1'b0));
endmodule
