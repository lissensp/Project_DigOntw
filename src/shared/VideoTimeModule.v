`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: VideoTimeModule
// Description: VGA timing generator, 640x480 @ 60Hz with a 25 MHz pixel clock.
//              Horizontal: 640 visible + 16 FP + 96 PW + 48 BP = 800
//              Vertical  : 480 visible + 10 FP + 2  PW + 33 BP = 525
//              Sync polarity: active low (same convention as original project).
//////////////////////////////////////////////////////////////////////////////////

module VideoTimeModule #(
    parameter WIDTH  = 640,
    parameter H_FP   = 16,
    parameter H_PW   = 96,
    parameter H_BP   = 48,
    parameter H_TOT  = WIDTH + H_FP + H_PW + H_BP,
    parameter H_bits = $clog2(H_TOT),

    parameter HEIGHT = 480,
    parameter V_FP   = 10,
    parameter V_PW   = 2,
    parameter V_BP   = 33,
    parameter V_TOT  = HEIGHT + V_FP + V_PW + V_BP,
    parameter V_bits = $clog2(V_TOT)
) (
    input  wire               iCLK,
    input  wire               iRST,
    output wire [H_bits-1:0]  oCountH,
    output wire [V_bits-1:0]  oCountV,
    output wire               oHS,
    output wire               oVS,
    output wire               oActive
);
wire w_EN;

counter #(.LIM(H_TOT))
Counter_H_inst (.iClk(iCLK), .iRst(iRST), .oQ(oCountH));

Counter_EN_RESET #(.LIM(V_TOT))
Counter_V_inst (.iClk(iCLK), .iRst(iRST), .iEN(w_EN), .oQ(oCountV));

assign w_EN = (oCountH == H_TOT - 1);

assign oHS = ~((oCountH >= (WIDTH + H_FP)) && (oCountH < (WIDTH + H_FP + H_PW)));
assign oVS = ~((oCountV >= (HEIGHT + V_FP)) && (oCountV < (HEIGHT + V_FP + V_PW)));
assign oActive = (oCountH < WIDTH) && (oCountV < HEIGHT);

endmodule
