`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/13/2026 11:44:37 AM
// Design Name: 
// Module Name: timer_1s
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module timer_1s #(
parameter CLK_FREQ = 25_000_000
)
(
input wire iClk, iRst, iEN,
output wire oQ
    );
localparam N = $clog2(CLK_FREQ-1);
wire [N-1:0] wCntOut;
Counter_EN_RESET #( .LIM(CLK_FREQ) )
counter_inst (.iClk(iClk), .iRst(iRst), .oQ(wCntOut), .iEN(iEN) );

assign oQ = (wCntOut == CLK_FREQ-1) ? 1 : 0;
endmodule
