`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: pacman_map
// Description: Pac-Man maze ROM (28x31) + pellet RAM.
//              MAP bit = 1 means wall. Pellets are loaded into RAM when the
//              game starts and cleared as Pac-Man eats them.
//              Retains the signaling style of the original pacman_Map_RAM.
//////////////////////////////////////////////////////////////////////////////////

module pacman_map #(
    parameter WIDTH  = 28,
    parameter HEIGHT = 31,
    parameter X_W    = $clog2(WIDTH),
    parameter Y_W    = $clog2(HEIGHT)
) (
    input  wire           iClk,
    input  wire           iRst,
    input  wire           iInGame,
    input  wire [X_W-1:0] iCountHG,   // tile X being rendered
    input  wire [Y_W-1:0] iCountVG,   // tile Y being rendered
    input  wire [X_W-1:0] iPacX,
    input  wire [Y_W-1:0] iPacY,
    input  wire           iEatEn,     // eat pellet at Pac-Man pos
    output wire           oIsWall,
    output wire           oIsPellet,
    output wire           oIsPac,
    output wire [3:0]     oAroundPacWall,   // {up,right,down,left}
    output reg  [9:0]     oPelletCount,
    // static wall query used by the movement logic
    input  wire [X_W-1:0] iQryX,
    input  wire [Y_W-1:0] iQryY,
    output wire           oQryWall
);
localparam N_PELLETS = 380;   // open cells in MAP below

reg  [WIDTH-1:0] MAP     [0:HEIGHT-1];
reg  [WIDTH-1:0] PELLETS [0:HEIGHT-1];
reg              PelletsLoaded;

wire in_bounds = (iQryX < WIDTH) && (iQryY < HEIGHT);
assign oQryWall = in_bounds ? MAP[iQryY][iQryX] : 1'b1;

assign oIsWall   = (iCountVG < HEIGHT) ? MAP[iCountVG][iCountHG] : 1'b1;
assign oIsPellet = (iCountVG < HEIGHT) ? PELLETS[iCountVG][iCountHG] : 1'b0;
assign oIsPac    = (iCountHG == iPacX) && (iCountVG == iPacY);

assign oAroundPacWall[0] = (iPacX > 0)         ? MAP[iPacY][iPacX-1] : 1'b1; // left
assign oAroundPacWall[1] = (iPacY+1 < HEIGHT)  ? MAP[iPacY+1][iPacX] : 1'b1; // down
assign oAroundPacWall[2] = (iPacX+1 < WIDTH)   ? MAP[iPacY][iPacX+1] : 1'b1; // right
assign oAroundPacWall[3] = (iPacY > 0)         ? MAP[iPacY-1][iPacX] : 1'b1; // up

integer i;

always @(posedge iClk) begin
    if (iRst) begin
        PelletsLoaded <= 0;
        oPelletCount  <= 0;
    end else if (iInGame) begin
        if (!PelletsLoaded) begin
            for (i = 0; i < HEIGHT; i = i + 1)
                PELLETS[i] <= ~MAP[i];
            PelletsLoaded <= 1;
            oPelletCount  <= N_PELLETS;
        end else if (iEatEn && PELLETS[iPacY][iPacX]) begin
            PELLETS[iPacY][iPacX] <= 0;
            oPelletCount <= oPelletCount - 1;
        end
    end else begin
        PelletsLoaded <= 0;
        oPelletCount  <= 0;
    end
end

initial begin
    MAP[0]  = 28'b1111111111111111111111111111;
    MAP[1]  = 28'b1000000000000110000000000001;
    MAP[2]  = 28'b1011110111110110111110111101;
    MAP[3]  = 28'b1011110111110110111110111101;
    MAP[4]  = 28'b1011110111110110111110111101;
    MAP[5]  = 28'b1000000000000000000000000001;
    MAP[6]  = 28'b1011110110111111110110111101;
    MAP[7]  = 28'b1011110110111111110110111101;
    MAP[8]  = 28'b1000000110000110000110000001;
    MAP[9]  = 28'b1111110111110110111110111111;
    MAP[10] = 28'b0000010111110110111110100000;
    MAP[11] = 28'b0000010110000000000110100000;
    MAP[12] = 28'b0000010110111001110110100000;
    MAP[13] = 28'b1111110110100000010110111111;
    MAP[14] = 28'b0000000000100000010000000000;
    MAP[15] = 28'b1111110110100000010110111111;
    MAP[16] = 28'b0000010110111111110110100000;
    MAP[17] = 28'b0000010110000000000110100000;
    MAP[18] = 28'b0000010110111111110110100000;
    MAP[19] = 28'b1111110110111111110110111111;
    MAP[20] = 28'b1000000000000110000000000001;
    MAP[21] = 28'b1011110111110110111110111101;
    MAP[22] = 28'b1011110111110110111110111101;
    MAP[23] = 28'b1000110000000000000000110001;
    MAP[24] = 28'b1110110110111111110110110111;
    MAP[25] = 28'b1110110110111111110110110111;
    MAP[26] = 28'b1000000110000110000110000001;
    MAP[27] = 28'b1011111111110110111111111101;
    MAP[28] = 28'b1011111111110110111111111101;
    MAP[29] = 28'b1000000000000000000000000001;
    MAP[30] = 28'b1111111111111111111111111111;
end
endmodule
