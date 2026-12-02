`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/17/2026 08:57:26 AM
// Design Name: 
// Module Name: Led_toggle_FM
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


module Led_toggle_FM(
input wire iClk, iRst, iPush,
output wire oLED
    );
localparam S0 = 3'b000;    
localparam S1 = 3'b001;
localparam S2 = 3'b010;
localparam S3 = 3'b100;
reg CD, iEN, wLED;
reg[2:0] rFSM_Current, wFSM_Next;
wire oTimer;

timer_1s
timer_1s_inst(.iClk(iClk), .iRst(iRst), .iEN(iEN), .oQ(oTimer));
always @(posedge iClk) begin
    if(iRst == 1 )begin //dit is S0
    rFSM_Current <= S0;
    end
    else begin 
    rFSM_Current <= wFSM_Next;
    end

end

always @(*)
begin 
case (rFSM_Current) 
S0 : wFSM_Next = S1;
S1 : 
    if(iPush == 1 ) begin 
    wFSM_Next = S2;
    iEN = 1;
    end
    else if(iPush == 0) begin
    wFSM_Next = S1; 
    iEN = 0;
    end
 S2 : 
    if(oTimer == 1) begin
    wFSM_Next = S3;
    iEN = 1;
    end
    else if (oTimer == 0) begin
    wFSM_Next = S2;
    iEN = 1;
    end
  S3 : 
    if(oTimer == 1) begin
    wFSM_Next = S1;
    iEN = 0;
    end
    else if(oTimer == 0) begin
    wFSM_Next = S3;
    iEN = 1;
    end
endcase
end
always @(*)begin 
if(rFSM_Current == S0) 
wLED = 0;
else if (rFSM_Current == S1)
wLED = 0;
else if (rFSM_Current == S2)
wLED = 1;
else if (rFSM_Current == S3)
wLED = 0;
end
assign oLED = wLED;
endmodule
