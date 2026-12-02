`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: top_pacman
// Description: Top level for the Pac-Man game on PYNQ-Z2.
//              iClk   : 125 MHz system clock (divided to 25 MHz pixel clock)
//              iBtn   : {btn3,btn2,btn1,btn0} = {up,down,left,right}
//              iStart : start push (e.g. sw0 edge or btn held at reset release)
//              oVGA*  : VGA outputs to the board's VGA port
//////////////////////////////////////////////////////////////////////////////////

module top_pacman (
    input  wire       iClk125,
    input  wire       iRst,        // active high (sw or btn)
    input  wire [3:0] iBtn,        // {up,down,left,right}
    input  wire       iStart,
    output wire       oVGA_HS,
    output wire       oVGA_VS,
    output wire [4:0] oVGA_R,
    output wire [4:0] oVGA_G,
    output wire [4:0] oVGA_B,
    output wire [3:0] oLED
);
// 25 MHz pixel clock from 125 MHz
reg [1:0] rDiv = 0;
always @(posedge iClk125) rDiv <= rDiv + 1;
wire wPixClk = rDiv[1];  // 31.25 MHz approx; for strict 25MHz use a PLL/MMCM

wire [9:0] wH, wV;
wire wHS, wVS, wActive;
wire wUp, wDown, wLeft, wRight, wStartP;

VideoTimeModule vga (
    .iCLK(wPixClk), .iRST(iRst),
    .oCountH(wH), .oCountV(wV), .oHS(wHS), .oVS(wVS), .oActive(wActive)
);

button_dir bU (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[3]), .oLevel(wUp),    .oPulse());
button_dir bD (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[2]), .oLevel(wDown),  .oPulse());
button_dir bL (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[1]), .oLevel(wLeft),  .oPulse());
button_dir bR (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[0]), .oLevel(wRight), .oPulse());
button_dir bS (.iClk(wPixClk), .iRst(iRst), .iBtn(iStart),  .oLevel(),       .oPulse(wStartP));

wire [4:0] wPacX, wPacY, wG0X, wG0Y, wG1X, wG1Y;
wire [4:0] wQryX, wQryY, wTileX, wTileY;
wire wQryWall, wInGame, wWin, wLose, wEatEn, wIsWall, wIsPellet;
wire [9:0] wPellets;
wire [15:0] wScore;

pacman_map map_inst (
    .iClk(wPixClk), .iRst(iRst), .iInGame(wInGame),
    .iCountHG(wTileX), .iCountVG(wTileY),
    .iPacX(wPacX), .iPacY(wPacY), .iEatEn(wEatEn),
    .oIsWall(wIsWall), .oIsPellet(wIsPellet), .oIsPac(),
    .oAroundPacWall(), .oPelletCount(wPellets),
    .iQryX(wQryX), .iQryY(wQryY), .oQryWall(wQryWall)
);

pacman_logic logic_inst (
    .iClk(wPixClk), .iRst(iRst), .iStart(wStartP),
    .iDirReq({wUp, wDown, wLeft, wRight}),
    .oPacX(wPacX), .oPacY(wPacY),
    .oG0X(wG0X), .oG0Y(wG0Y), .oG1X(wG1X), .oG1Y(wG1Y),
    .oInGame(wInGame), .oWin(wWin), .oLose(wLose), .oScore(wScore),
    .oEatEn(wEatEn), .iPelletCount(wPellets),
    .oQryX(wQryX), .oQryY(wQryY), .iQryWall(wQryWall)
);

wire [7:0] wR, wG, wB;
pacman_render render_inst (
    .iClk(wPixClk), .iRst(iRst),
    .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .iIsWall(wIsWall), .iIsPellet(wIsPellet),
    .iPacX(wPacX), .iPacY(wPacY),
    .iG0X(wG0X), .iG0Y(wG0Y), .iG1X(wG1X), .iG1Y(wG1Y),
    .iWin(wWin), .iLose(wLose),
    .oTileX(wTileX), .oTileY(wTileY),
    .oRed(wR), .oGreen(wG), .oBlue(wB)
);

assign oVGA_HS = wHS;
assign oVGA_VS = wVS;
assign oVGA_R  = wActive ? wR[7:3] : 5'b0;
assign oVGA_G  = wActive ? wG[7:3] : 5'b0;
assign oVGA_B  = wActive ? wB[7:3] : 5'b0;
assign oLED    = {wLose, wWin, wInGame, ~iRst};

endmodule
