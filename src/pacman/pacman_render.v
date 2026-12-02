`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: pacman_render
// Description: Pixel renderer for Pac-Man. 16 px tiles; playfield 28x16=448
//              wide, centered at x offset 96. Map has 31 rows; the bottom
//              all-wall row is clipped by the 480-line display.
//////////////////////////////////////////////////////////////////////////////////

module pacman_render #(
    parameter TILE   = 16,
    parameter MAP_W  = 28,
    parameter MAP_H  = 31,
    parameter X_OFF  = 96,
    parameter X_W    = 5,
    parameter Y_W    = 5
) (
    input  wire        iClk,
    input  wire        iRst,
    input  wire [9:0]  iCountH,
    input  wire [9:0]  iCountV,
    input  wire        iActive,
    input  wire        iIsWall,
    input  wire        iIsPellet,
    input  wire [X_W-1:0] iPacX,
    input  wire [Y_W-1:0] iPacY,
    input  wire [X_W-1:0] iG0X,
    input  wire [Y_W-1:0] iG0Y,
    input  wire [X_W-1:0] iG1X,
    input  wire [Y_W-1:0] iG1Y,
    input  wire        iWin,
    input  wire        iLose,
    output wire [X_W-1:0] oTileX,
    output wire [Y_W-1:0] oTileY,
    output reg  [7:0]  oRed,
    output reg  [7:0]  oGreen,
    output reg  [7:0]  oBlue
);
wire in_field = iActive && (iCountH >= X_OFF) && (iCountH < X_OFF + MAP_W*TILE);
assign oTileX = in_field ? (iCountH - X_OFF) >> 4 : 0;
assign oTileY = in_field ? (iCountV >> 4) : 0;

wire [3:0] px = iCountH[3:0];
wire [3:0] py = iCountV[3:0];

// pellet dot: 4x4 in tile centre; pac/ghost bodies: 12x12 disc-ish
wire pellet_dot = iIsPellet && (px>=6 && px<=9) && (py>=6 && py<=9);
wire at_pac  = (oTileX == iPacX) && (oTileY == iPacY);
wire at_g0   = (oTileX == iG0X)  && (oTileY == iG0Y);
wire at_g1   = (oTileX == iG1X)  && (oTileY == iG1Y);
wire body    = (px>=2 && px<=13) && (py>=2 && py<=13);

always @(*) begin
    oRed = 0; oGreen = 0; oBlue = 0;
    if (in_field) begin
        if (iIsWall) begin
            oBlue = 8'hC0;
        end else if (at_pac && body) begin
            oRed = 8'hFF; oGreen = 8'hFF;
        end else if (at_g0 && body) begin
            oRed = 8'hFF;
        end else if (at_g1 && body) begin
            oRed = 8'hFF; oGreen = 8'h80; oBlue = 8'hC0;
        end else if (pellet_dot) begin
            oRed = 8'hFF; oGreen = 8'hFF; oBlue = 8'hFF;
        end
    end
    // end-of-game overlay tint (border region)
    if (!in_field && iActive) begin
        if (iWin)       oGreen = 8'h20;
        else if (iLose) oRed   = 8'h20;
    end
end
endmodule
