`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: top_store
// Description: Game-store top for PYNQ-Z2. The block design (design_1.bd)
//              contains Zynq PS + a dual-channel AXI GPIO; this module wires
//              GPIO into the SAME game signaling used by top_games:
//                gpio1[2:0]  = iSel        (game select, from software)
//                gpio1[3]    = iStart      (level; PS pulses it)
//                gpio1[4]    = iFire       (level)
//                gpio1[5]    = use physical buttons instead of GPIO
//                gpio2[7:0]  = QR data byte
//                gpio2[14:8] = QR byte addr
//                gpio2[15]   = QR write strobe
//                gpio2[16]   = QR overlay show/hide
//              Physical buttons stay usable when gpio1[5] is set.
//////////////////////////////////////////////////////////////////////////////////

module top_store (
    inout  wire [14:0] DDR_addr,
    inout  wire [2:0]  DDR_ba,
    inout  wire        DDR_cas_n,
    inout  wire        DDR_ck_n,
    inout  wire        DDR_ck_p,
    inout  wire        DDR_cke,
    inout  wire        DDR_cs_n,
    inout  wire [3:0]  DDR_dm,
    inout  wire [31:0] DDR_dq,
    inout  wire [3:0]  DDR_dqs_n,
    inout  wire [3:0]  DDR_dqs_p,
    inout  wire        DDR_odt,
    inout  wire        DDR_ras_n,
    inout  wire        DDR_reset_n,
    inout  wire        DDR_we_n,
    inout  wire        FIXED_IO_ddr_vrn,
    inout  wire        FIXED_IO_ddr_vrp,
    inout  wire [53:0] FIXED_IO_mio,
    inout  wire        FIXED_IO_ps_clk,
    inout  wire        FIXED_IO_ps_porb,
    inout  wire        FIXED_IO_ps_srstb,

    input  wire        iClk125,
    input  wire        iRst,
    input  wire [3:0]  iBtn,
    input  wire        iBtnStart,
    input  wire        iBtnFire,
    output wire        oVGA_HS,
    output wire        oVGA_VS,
    output wire [4:0]  oVGA_R,
    output wire [4:0]  oVGA_G,
    output wire [4:0]  oVGA_B,
    output wire [3:0]  oLED
);
// ---- block design: Zynq PS + dual AXI GPIO ----
wire [31:0] wGpio1, wGpio2;
design_1_wrapper bd (
    .DDR_addr(DDR_addr), .DDR_ba(DDR_ba), .DDR_cas_n(DDR_cas_n),
    .DDR_ck_n(DDR_ck_n), .DDR_ck_p(DDR_ck_p), .DDR_cke(DDR_cke),
    .DDR_cs_n(DDR_cs_n), .DDR_dm(DDR_dm), .DDR_dq(DDR_dq),
    .DDR_dqs_n(DDR_dqs_n), .DDR_dqs_p(DDR_dqs_p), .DDR_odt(DDR_odt),
    .DDR_ras_n(DDR_ras_n), .DDR_reset_n(DDR_reset_n), .DDR_we_n(DDR_we_n),
    .FIXED_IO_ddr_vrn(FIXED_IO_ddr_vrn), .FIXED_IO_ddr_vrp(FIXED_IO_ddr_vrp),
    .FIXED_IO_mio(FIXED_IO_mio), .FIXED_IO_ps_clk(FIXED_IO_ps_clk),
    .FIXED_IO_ps_porb(FIXED_IO_ps_porb), .FIXED_IO_ps_srstb(FIXED_IO_ps_srstb),
    .gpio_rtl_tri_o(wGpio1), .gpio2_rtl_tri_o(wGpio2)
);

wire [2:0] wSelGpio   = wGpio1[2:0];
wire       wStartGpio = wGpio1[3];
wire       wFireGpio  = wGpio1[4];
wire       wPhysEn    = wGpio1[5];

// ---- VGA / inputs (identical signaling to top_games) ----
reg [1:0] rDiv = 0;
always @(posedge iClk125) rDiv <= rDiv + 1;
wire wPixClk = rDiv[1];

wire [9:0] wH, wV;
wire wHS, wVS, wActive;
wire wUp, wDown, wLeft, wRight, wStartP, wFireP;

VideoTimeModule vga (
    .iCLK(wPixClk), .iRST(iRst),
    .oCountH(wH), .oCountV(wV), .oHS(wHS), .oVS(wVS), .oActive(wActive)
);

button_dir bU (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[3]),   .oLevel(wUp),    .oPulse());
button_dir bD (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[2]),   .oLevel(wDown),  .oPulse());
button_dir bL (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[1]),   .oLevel(wLeft),  .oPulse());
button_dir bR (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtn[0]),   .oLevel(wRight), .oPulse());
button_dir bS (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtnStart), .oLevel(),       .oPulse(wStartP));
button_dir bF (.iClk(wPixClk), .iRst(iRst), .iBtn(iBtnFire),  .oLevel(),       .oPulse(wFireP));

wire       wStart = wPhysEn ? wStartP : wStartGpio;
wire       wFire  = wPhysEn ? wFireP  : wFireGpio;
wire [2:0] iSel   = wPhysEn ? 3'b000  : wSelGpio;
wire [3:0] wDir   = {wUp, wDown, wLeft, wRight};

// ---- games (same instances as top_games) ----
wire [4:0] pPacX,pPacY,pG0X,pG0Y,pG1X,pG1Y,pQryX,pQryY,pTileX,pTileY;
wire pQryWall,pInGame,pWin,pLose,pEat,pIsWall,pIsPellet;
wire [9:0] pPellets; wire [15:0] pScore;
wire [7:0] pR,pG,pB;

pacman_map map_i (.iClk(wPixClk), .iRst(iRst), .iInGame(pInGame),
    .iCountHG(pTileX), .iCountVG(pTileY), .iPacX(pPacX), .iPacY(pPacY),
    .iEatEn(pEat), .oIsWall(pIsWall), .oIsPellet(pIsPellet), .oIsPac(),
    .oAroundPacWall(), .oPelletCount(pPellets),
    .iQryX(pQryX), .iQryY(pQryY), .oQryWall(pQryWall));

pacman_logic log_i (.iClk(wPixClk), .iRst(iRst), .iStart(wStart && iSel==3'b000),
    .iDirReq(wDir), .oPacX(pPacX), .oPacY(pPacY),
    .oG0X(pG0X), .oG0Y(pG0Y), .oG1X(pG1X), .oG1Y(pG1Y),
    .oInGame(pInGame), .oWin(pWin), .oLose(pLose),
    .oScore(pScore), .oEatEn(pEat), .iPelletCount(pPellets),
    .oQryX(pQryX), .oQryY(pQryY), .iQryWall(pQryWall));

pacman_render ren_p (.iClk(wPixClk), .iRst(iRst),
    .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .iIsWall(pIsWall), .iIsPellet(pIsPellet),
    .iPacX(pPacX), .iPacY(pPacY), .iG0X(pG0X), .iG0Y(pG0Y),
    .iG1X(pG1X), .iG1Y(pG1Y), .iWin(pWin), .iLose(pLose),
    .oTileX(pTileX), .oTileY(pTileY), .oRed(pR), .oGreen(pG), .oBlue(pB));

wire [7:0] sR,sG,sB,  bbR,bbG,bbB,  dR,dG,dB,  k3R,k3G,k3B,  kR,kG,kB;
wire [2:0] sSt,bbSt,dSt,k3St,kSt;

snake_game   g_snake (.iClk(wPixClk), .iRst(iRst), .iStart(wStart && iSel==3'b001),
    .iDirReq(wDir), .iFire(wFire), .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .oRed(sR), .oGreen(sG), .oBlue(sB), .oState(sSt));

bubble_game  g_bub (.iClk(wPixClk), .iRst(iRst), .iStart(wStart && iSel==3'b010),
    .iDirReq(wDir), .iFire(wFire), .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .oRed(bbR), .oGreen(bbG), .oBlue(bbB), .oState(bbSt));

raycast_game #(.VARIANT(0)) g_doom (.iClk(wPixClk), .iRst(iRst), .iStart(wStart && iSel==3'b011),
    .iDirReq(wDir), .iFire(wFire), .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .oRed(dR), .oGreen(dG), .oBlue(dB), .oState(dSt));

raycast_game #(.VARIANT(1)) g_duke3d (.iClk(wPixClk), .iRst(iRst), .iStart(wStart && iSel==3'b100),
    .iDirReq(wDir), .iFire(wFire), .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .oRed(k3R), .oGreen(k3G), .oBlue(k3B), .oState(k3St));

duke_game    g_duke (.iClk(wPixClk), .iRst(iRst), .iStart(wStart && iSel==3'b101),
    .iDirReq(wDir), .iFire(wFire), .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .oRed(kR), .oGreen(kG), .oBlue(kB), .oState(kSt));

// ---- QR overlay ----
wire wQrOn, wQrBit;
qr_overlay qr (.iClk(wPixClk), .iRst(iRst),
    .iWData(wGpio2[7:0]),
    .iWCtrl({wGpio2[16], wGpio2[15], wGpio2[14:8]}),
    .iCountH(wH), .iCountV(wV), .iActive(wActive),
    .oOnQr(wQrOn), .oQrBit(wQrBit));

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
    if (wQrOn) {mR,mG,mB} = wQrBit ? 24'h000000 : 24'hFFFFFF; // QR on white
end

assign oVGA_HS = wHS;
assign oVGA_VS = wVS;
assign oVGA_R  = wActive ? mR[7:3] : 5'b0;
assign oVGA_G  = wActive ? mG[7:3] : 5'b0;
assign oVGA_B  = wActive ? mB[7:3] : 5'b0;
assign oLED    = {mSt[2], mSt[1], mSt[0], wQrOn ? 1'b1 : ~iRst};

endmodule
