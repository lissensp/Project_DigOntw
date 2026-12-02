`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: pacman_logic
// Description: Pac-Man game logic. Tile-step movement for Pac-Man (requested
//              direction applied when the path is free) and two ghosts:
//              ghost 0 chases (greedy Manhattan), ghost 1 picks randomly.
//              States: IDLE -> PLAY -> WIN/LOSE.
//////////////////////////////////////////////////////////////////////////////////

module pacman_logic #(
    parameter WIDTH   = 28,
    parameter HEIGHT  = 31,
    parameter X_W     = $clog2(WIDTH),
    parameter Y_W     = $clog2(HEIGHT),
    parameter MOVE_DIV = 21               // tick = clk/2^21 (~12 steps/s @25MHz)
) (
    input  wire           iClk,
    input  wire           iRst,
    input  wire           iStart,         // pulse to start
    input  wire [3:0]     iDirReq,        // {up,down,left,right} one-hot-ish
    output reg  [X_W-1:0] oPacX,
    output reg  [Y_W-1:0] oPacY,
    output reg  [X_W-1:0] oG0X,
    output reg  [Y_W-1:0] oG0Y,
    output reg  [X_W-1:0] oG1X,
    output reg  [Y_W-1:0] oG1Y,
    output reg            oInGame,
    output reg            oWin,
    output reg            oLose,
    output reg  [15:0]    oScore,
    output wire           oEatEn,
    input  wire [9:0]     iPelletCount,
    // wall query port into pacman_map
    output reg  [X_W-1:0] oQryX,
    output reg  [Y_W-1:0] oQryY,
    input  wire           iQryWall
);
localparam S_IDLE = 2'd0, S_PLAY = 2'd1, S_WIN = 2'd2, S_LOSE = 2'd3;

// directions: 0=left 1=down 2=right 3=up (matches oAroundPacWall order)
localparam D_LEFT = 2'd0, D_DOWN = 2'd1, D_RIGHT = 2'd2, D_UP = 2'd3;

reg [1:0] rState;
reg       rSeenPellets;   // pellets loaded before we allow the win check
reg [1:0] rDir, rDirWant;
reg [1:0] rG0Dir, rG1Dir;
reg [MOVE_DIV-1:0] rDiv;
reg [31:0] rLfsr;

wire wTick = (rDiv == {MOVE_DIV{1'b1}});

always @(posedge iClk) begin
    if (iRst) rDiv <= 0;
    else      rDiv <= rDiv + 1;
end

// ---- wall lookup helper (combinational query port is registered here) ----
// We compute walls for candidate moves directly with a function on the query
// port: since map queries are combinational, we can multiplex oQryX/Y.
// Simpler: replicate wall test via around-walls for pac; for ghosts we use a
// second combinational path through the same query port in a small FSM.
// To keep the design single-ported we pipeline: ghosts evaluate on tick only.

function [2:0] rev_dir(input [1:0] d);
    case (d)
        D_LEFT:  rev_dir = D_RIGHT;
        D_RIGHT: rev_dir = D_LEFT;
        D_UP:    rev_dir = D_DOWN;
        default: rev_dir = D_UP;
    endcase
endfunction

// ghost candidate evaluation happens combinationally off oQryX/Y;
// we evaluate all 4 neighbours serially is overkill - instead we let the
// map expose walls for the tile *around* a position via oAroundPacWall only
// for pac. For ghosts we approximate with the same query port by scanning
// one candidate direction per clock cycle using a sub-step counter.
// Scan schedule: cycles 0-3 ghost0 neighbours, 4-7 ghost1, 8-11 pac.
reg [3:0] rScan;
reg [3:0] rG0Free, rG1Free;

always @(*) begin
    if (rScan < 4) begin
        case (rScan[1:0])
            D_LEFT:  begin oQryX = oG0X-1; oQryY = oG0Y;   end
            D_RIGHT: begin oQryX = oG0X+1; oQryY = oG0Y;   end
            D_UP:    begin oQryX = oG0X;   oQryY = oG0Y-1; end
            default: begin oQryX = oG0X;   oQryY = oG0Y+1; end
        endcase
    end else if (rScan < 8) begin
        case (rScan[1:0])
            D_LEFT:  begin oQryX = oG1X-1; oQryY = oG1Y;   end
            D_RIGHT: begin oQryX = oG1X+1; oQryY = oG1Y;   end
            D_UP:    begin oQryX = oG1X;   oQryY = oG1Y-1; end
            default: begin oQryX = oG1X;   oQryY = oG1Y+1; end
        endcase
    end else begin
        case (rScan[1:0])
            D_LEFT:  begin oQryX = oPacX-1; oQryY = oPacY;   end
            D_RIGHT: begin oQryX = oPacX+1; oQryY = oPacY;   end
            D_UP:    begin oQryX = oPacX;   oQryY = oPacY-1; end
            default: begin oQryX = oPacX;   oQryY = oPacY+1; end
        endcase
    end
end

always @(posedge iClk) begin
    if (iRst || !oInGame) begin
        rScan   <= 0;
        rG0Free <= 4'b0000;
        rG1Free <= 4'b0000;
        rPacFree <= 4'b0000;
    end else begin
        rScan <= rScan + 1;
        if (rScan < 4)       rG0Free[rScan[1:0]]  <= ~iQryWall;
        else if (rScan < 8)  rG1Free[rScan[1:0]]  <= ~iQryWall;
        else if (rScan < 12) rPacFree[rScan[1:0]] <= ~iQryWall;
    end
end

reg [3:0] rPacFree;
wire [X_W-1:0] pac_next_x = (rDir==D_LEFT)?oPacX-1:(rDir==D_RIGHT)?oPacX+1:oPacX;
wire [Y_W-1:0] pac_next_y = (rDir==D_UP)?oPacY-1:(rDir==D_DOWN)?oPacY+1:oPacY;
wire [X_W-1:0] pac_want_x = (rDirWant==D_LEFT)?oPacX-1:(rDirWant==D_RIGHT)?oPacX+1:oPacX;
wire [Y_W-1:0] pac_want_y = (rDirWant==D_UP)?oPacY-1:(rDirWant==D_DOWN)?oPacY+1:oPacY;

function [1:0] best_dir;
    input [3:0] free;
    input [1:0] cur;
    input [X_W-1:0] gx; input [Y_W-1:0] gy;
    input [X_W-1:0] tx; input [Y_W-1:0] ty;
    reg [15:0] d_best, d;
    reg [2:0] k;
    reg [X_W-1:0] cx;
    reg [Y_W-1:0] cy;
    begin
        d_best = 16'hFFFF;
        best_dir = cur;
        for (k = 0; k < 4; k = k + 1) begin
            if (free[k] && k != rev_dir(cur)) begin
                cx = (k==D_LEFT)?gx-1:(k==D_RIGHT)?gx+1:gx;
                cy = (k==D_UP)?gy-1:(k==D_DOWN)?gy+1:gy;
                d = ((cx>tx)?(cx-tx):(tx-cx)) + ((cy>ty)?(cy-ty):(ty-cy));
                if (d < d_best) begin d_best = d; best_dir = k[1:0]; end
            end
        end
        if (d_best == 16'hFFFF) best_dir = rev_dir(cur); // dead end: reverse
    end
endfunction

wire ghost_hit = ((oG0X==oPacX)&&(oG0Y==oPacY)) || ((oG1X==oPacX)&&(oG1Y==oPacY));
assign oEatEn = wTick && oInGame;

always @(posedge iClk) begin
    if (iRst) begin
        rState   <= S_IDLE;
        oInGame  <= 0; oWin <= 0; oLose <= 0;
        oPacX <= 14; oPacY <= 23;
        oG0X  <= 13; oG0Y  <= 11;
        oG1X  <= 14; oG1Y  <= 11;
        rDir <= D_LEFT; rDirWant <= D_LEFT;
        rG0Dir <= D_LEFT; rG1Dir <= D_RIGHT;
        oScore <= 0;
        rLfsr <= 32'hACE1;
    end else begin
        rLfsr <= {rLfsr[30:0], rLfsr[31]^rLfsr[21]^rLfsr[1]^rLfsr[0]};
        case (rState)
            S_IDLE: begin
                oWin <= 0; oLose <= 0;
                if (iStart) begin
                    rState  <= S_PLAY;
                    oInGame <= 1;
                    oScore  <= 0;
                    rSeenPellets <= 0;
                    oPacX <= 14; oPacY <= 23;
                    oG0X <= 13; oG0Y <= 11; oG1X <= 14; oG1Y <= 11;
                    rDir <= D_LEFT; rDirWant <= D_LEFT;
                end
            end
            S_PLAY: begin
                // direction request
                if (iDirReq[3])      rDirWant <= D_UP;
                else if (iDirReq[2]) rDirWant <= D_DOWN;
                else if (iDirReq[1]) rDirWant <= D_LEFT;
                else if (iDirReq[0]) rDirWant <= D_RIGHT;

                if (wTick) begin
                    // apply requested dir if free, else keep current if free
                    if (rPacFree[rDirWant])      rDir <= rDirWant;
                    if (rPacFree[rDirWant] || rPacFree[rDir]) begin
                        if (rPacFree[rDirWant]) begin
                            oPacX <= pac_want_x; oPacY <= pac_want_y;
                        end else begin
                            oPacX <= pac_next_x; oPacY <= pac_next_y;
                        end
                    end
                    // ghosts: ghost0 chases, ghost1 random-ish
                    rG0Dir <= best_dir(rG0Free, rG0Dir, oG0X, oG0Y, oPacX, oPacY);
                    if (rG1Free[rLfsr[1:0]] && rLfsr[1:0] != rev_dir(rG1Dir))
                        rG1Dir <= rLfsr[1:0];
                    else if (!rG1Free[rG1Dir])
                        rG1Dir <= rev_dir(rG1Dir);

                    case (best_dir(rG0Free, rG0Dir, oG0X, oG0Y, oPacX, oPacY))
                        D_LEFT:  oG0X <= oG0X-1;
                        D_RIGHT: oG0X <= oG0X+1;
                        D_UP:    oG0Y <= oG0Y-1;
                        default: oG0Y <= oG0Y+1;
                    endcase
                    case (rG1Dir)
                        D_LEFT:  if (rG1Free[D_LEFT])  oG1X <= oG1X-1;
                        D_RIGHT: if (rG1Free[D_RIGHT]) oG1X <= oG1X+1;
                        D_UP:    if (rG1Free[D_UP])    oG1Y <= oG1Y-1;
                        default: if (rG1Free[D_DOWN])  oG1Y <= oG1Y+1;
                    endcase

                    oScore <= oScore + 1;
                end
                if (iPelletCount != 0) rSeenPellets <= 1;
                if (ghost_hit) begin
                    rState <= S_LOSE; oInGame <= 0; oLose <= 1;
                end else if (rSeenPellets && iPelletCount == 0) begin
                    rState <= S_WIN; oInGame <= 0; oWin <= 1;
                end
            end
            default: begin
                if (iStart) begin rState <= S_IDLE; oWin <= 0; oLose <= 0; end
            end
        endcase
    end
end
endmodule
