`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/27/2026 09:48:02 AM
// Design Name: 
// Module Name: Counter_EN_RESET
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


module Counter_EN_RESET #(
parameter LIM = 150,
parameter N = $clog2(LIM - 1)
)
(
input wire iClk, iRst, iEN,
output wire [N-1:0] oQ
    );
reg [N-1:0] r_Cntcurr;
wire [N-1:0] w_CntNext;   
always @(posedge iClk) begin
    if (iRst == 1)
         r_Cntcurr <= 0;
    else if (iEN == 1) begin
        if (r_Cntcurr == LIM - 1)
            r_Cntcurr <= 0;
        else
            r_Cntcurr <= w_CntNext;
    end

end
assign w_CntNext = r_Cntcurr + 1;
assign oQ = r_Cntcurr;
endmodule
