`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: top_games
// Description: Game-library top for PYNQ-Z2. Same signaling as top_pacman
//              (VGA timing + debounced buttons) but a switch-selectable game:
//                iSel 000 = Pac-Man
//                iSel 001 = Snake
//                iSel 010 = Bubble Breaker
//                iSel 011 = DOOM-lite (raycaster)
//                iSel 100 = DUKE 3D-lite (raycaster, duke map/palette)
//                iSel 101 = DUKE-lite platformer (Duke Nukem 1/2 style)
//////////////////////////////////////////////////////////////////////////////////

module top_games (
    input  wire       iClk125,
    input  wire       iRst,
    input  wire [3:0] iBtn,        // {up,down,left,right}
    input  wire       iStart,
    input  wire       iFire,
    input  wire [2:0] iSel,
    output wire       oVGA_HS,
    output wire       oVGA_VS,
    output wire [4:0] oVGA_R,
    output wire [4:0] oVGA_G,
    output wire [4:0] oVGA_B,
    output wire [3:0] oLED
);
reg [1:0] rDiv = 0;
always @(posedge iClk125) rDiv <= rDiv + 1;
wire wPixClk = rDiv[1];

wire [9:0] wH, wV;
wire wHS, wVS, wActive;
wire wUp, wDown, wLeft, wRight, wStartP, wFireP, wFireL;

VideoTimeModule vga (
    .iCLK(wPixClk), .iRST(iRst),
    .oCountH(wH), .oCountV(wV), .oHS(wHS), .oVS(wVS), .oActive(wActive)
);

button_dir bU (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[3]), .oLevel(wUp),    .oPulse());
button_dir bD (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[2]), .oLevel(wDown),  .oPulse());
button_dir bL (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[1]), .oLevel(wLeft),  .oPulse());
button_dir bR (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[0]), .oLevel(wRight), .oPulse());
button_dir bS (.iClk(wPixClk), .iRst(iRst), .iBtn(iStart),  .oLevel(),       .oPulse(wStartP));
button_dir bF (.iClk(wPixClk), .iRst(iRst), .iBtn(iFire),   .oLevel(wFireL), .oPulse(wFireP));

// ---- Pac-Man ----
wire [4:0] pPacX,pPacY,pG0X,pG0Y,pG1X,pG1Y,pQryX,pQryY,pTileX,pTileY;
wire pQryWall,pInGame,pWin,pLose,pEat,pIsWall,pIsPellet;
wire [9:0] pPellets; wire [15:0] pScore;
wire [7:0] pR,pG,pB;

pacman_map map_i (.iClk(wPixClk), .iRst(iRst), .iInGame(pInGame),
    .iCountHG(pTileX), .iCountVG(pTileY), .iPacX(pPacX), .iPacY(pPacY),
    .iEatEn(pEat), .oIsWall(pIsWall), .oIsPellet(pIsPellet), .oIsPac(),
    .oAroundPacWall(), .oPelletCount(pPellets),
    .iQryX(pQryX), .iQryY(pQryY), .oQryWall(pQryWall));

wire wStartSel = wStartP && (iSel == 3'b000);
pacman_logic log_i (.iClk(wPixClk), .iRst(iRst), .iStart(wStartSel),
    .iDirReq({wUp,wDown,wLeft,wRight}),
    .oPacX(pPacX), .oPacY(pPacY), .oG0X(pG0X), .oG0Y(pG0Y),
    .oG1X(pG1X), .oG1Y(pG1Y), .oInGame(pInGame), .oWin(pWin), .oLose(pLose),
    .oScore(pScore), .oEatEn(pEat), .iPelletCount(pPellets),
    .oQryX(pQryX), .oQryY(pQryY), .iQryWall(pQryWall));

pacman_render ren_p (.iClk(wPixClk), .iRst(iRst),
    .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .iIsWall(pIsWall), .iIsPellet(pIsPellet),
    .iPacX(pPacX), .iPacY(pPacY), .iG0X(pG0X), .iG0Y(pG0Y),
    .iG1X(pG1X), .iG1Y(pG1Y), .iWin(pWin), .iLose(pLose),
    .oTileX(pTileX), .oTileY(pTileY), .oRed(pR), .oGreen(pG), .oBlue(pB));

// ---- other games ----
wire [7:0] sR,sG,sB,  bbR,bbG,bbB,  dR,dG,dB,  k3R,k3G,k3B,  kR,kG,kB;
wire [2:0] sSt,bbSt,dSt,k3St,kSt;

snake_game   g_snake (.iClk(wPixClk), .iRst(iRst), .iStart(wStartP && iSel==3'b001),
    .iDirReq({wUp,wDown,wLeft,wRight}), .iFire(wFireP),
    .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .oRed(sR), .oGreen(sG), .oBlue(sB), .oState(sSt));

bubble_game  g_bub (.iClk(wPixClk), .iRst(iRst), .iStart(wStartP && iSel==3'b010),
    .iDirReq({wUp,wDown,wLeft,wRight}), .iFire(wFireP),
    .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .oRed(bbR), .oGreen(bbG), .oBlue(bbB), .oState(bbSt));

raycast_game #(.VARIANT(0)) g_doom (.iClk(wPixClk), .iRst(iRst),
    .iStart(wStartP && iSel==3'b011),
    .iDirReq({wUp,wDown,wLeft,wRight}), .iFire(wFireP),
    .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .oRed(dR), .oGreen(dG), .oBlue(dB), .oState(dSt));

raycast_game #(.VARIANT(1)) g_duke3d (.iClk(wPixClk), .iRst(iRst),
    .iStart(wStartP && iSel==3'b100),
    .iDirReq({wUp,wDown,wLeft,wRight}), .iFire(wFireP),
    .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .oRed(k3R), .oGreen(k3G), .oBlue(k3B), .oState(k3St));

duke_game    g_duke (.iClk(wPixClk), .iRst(iRst), .iStart(wStartP && iSel==3'b101),
    .iDirReq({wUp,wDown,wLeft,wRight}), .iFire(wFireP),
    .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .oRed(kR), .oGreen(kG), .oBlue(kB), .oState(kSt));

// ---- mux ----
reg [7:0] mR, mG, mB;
reg [2:0] mSt;
always @(*) begin
    case (iSel)
        3'b000:  begin mR=pR;  mG=pG;  mB=pB;  mSt={pLose,pWin,pInGame}; end
        3'b001:  begin mR=sR;  mG=sG;  mB=sB;  mSt=sSt;  end
        3'b010:  begin mR=bbR; mG=bbG; mB=bbB; mSt=bbSt; end
        3'b011:  begin mR=dR;  mG=dG;  mB=dB;  mSt=dSt;  end
        3'b100:  begin mR=k3R; mG=k3G; mB=k3B; mSt=k3St; end
        default: begin mR=kR;  mG=kG;  mB=kB;  mSt=kSt;  end
    endcase
end

assign oVGA_HS = wHS;
assign oVGA_VS = wVS;
assign oVGA_R  = wActive ? mR[7:3] : 5'b0;
assign oVGA_G  = wActive ? mG[7:3] : 5'b0;
assign oVGA_B  = wActive ? mB[7:3] : 5'b0;
assign oLED    = {mSt[2], mSt[1], mSt[0], ~iRst};

endmodule
