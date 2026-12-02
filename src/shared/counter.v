`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/13/2026 10:35:23 AM
// Design Name: 
// Module Name: counter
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


module counter #(
parameter LIM = 150,
parameter N = $clog2(LIM - 1)
)
(
input wire iClk, iRst,
output wire [N-1:0] oQ
    );
reg [N-1:0] r_Cntcurr;
wire [N-1:0] w_CntNext;   
always @(posedge iClk)
 if(iRst == 1)
   r_Cntcurr <= 0;
 else
   if (r_Cntcurr == LIM - 1)
       r_Cntcurr <= 0;
   else
       r_Cntcurr <= w_CntNext;
assign w_CntNext  = r_Cntcurr + 1; //telt binair op anders 2b'1 of voor 2 2b'10
assign oQ = r_Cntcurr;
endmodule
