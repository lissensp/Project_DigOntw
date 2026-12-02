`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: snake_game
// Description: Snake. 40x30 grid of 16px tiles (640x480 exactly).
//              Snake = ring buffer of up to 128 segments. Food spawned by LFSR.
//              Same port contract as every game in the library.
//////////////////////////////////////////////////////////////////////////////////

module snake_game #(
    parameter GW    = 40,
    parameter GH    = 30,
    parameter MAXLEN = 128,
    parameter MOVE_DIV = 22               // ~6 moves/s @ 25 MHz
) (
    input  wire        iClk,
    input  wire        iRst,
    input  wire        iStart,
    input  wire [3:0]  iDirReq,           // {up,down,left,right}
    input  wire        iFire,             // unused
    input  wire [9:0]  iCountH,
    input  wire [9:0]  iCountV,
    input  wire        iActive,
    output reg  [7:0]  oRed,
    output reg  [7:0]  oGreen,
    output reg  [7:0]  oBlue,
    output reg  [2:0]  oState             // 0=idle 1=play 2=win 3=lose
);
localparam X_W = 6, Y_W = 5, L_W = 7;
localparam D_LEFT=0, D_DOWN=1, D_RIGHT=2, D_UP=3;

reg [X_W-1:0] segx [0:MAXLEN-1];
reg [Y_W-1:0] segy [0:MAXLEN-1];
reg [L_W-1:0] head, tail, len;
reg [1:0] dir;
reg [X_W-1:0] foodx;
reg [Y_W-1:0] foody;
reg [MOVE_DIV-1:0] div;
reg [31:0] lfsr;
reg playing;

wire tick = (div == {MOVE_DIV{1'b1}});
always @(posedge iClk) div <= div + 1;

wire [X_W-1:0] nx = (dir==D_LEFT)?segx[head]-1:(dir==D_RIGHT)?segx[head]+1:segx[head];
wire [Y_W-1:0] ny = (dir==D_UP)?segy[head]-1:(dir==D_DOWN)?segy[head]+1:segy[head];

// self-collision + is-snake query for rendering: linear scan (128 entries,
// combinational; coarse but small enough for this project)
integer k;
reg [L_W-1:0] idx;
reg hit_self, is_body;
always @(*) begin
    hit_self = 0; is_body = 0;
    for (k = 0; k < MAXLEN; k = k + 1) begin
        idx = head - k[L_W-1:0];              // wraps mod 128
        if (playing && k < len && segx[idx] < GW) begin
            if (segx[idx]==nx && segy[idx]==ny) hit_self = 1;
            if (segx[idx]==(iCountH>>4) && segy[idx]==(iCountV>>4)) is_body = 1;
        end
    end
end

wire wall_hit = (nx >= GW) || (ny >= GH);

always @(posedge iClk) begin
    if (iRst) begin
        oState <= 0; playing <= 0;
        head <= 0; tail <= 0; len <= 3;
        dir <= D_RIGHT; lfsr <= 32'h5EED;
        foodx <= 20; foody <= 15;
        segx[0] <= 10; segy[0] <= 15;
        segx[1] <= 9;  segy[1] <= 15;
        segx[2] <= 8;  segy[2] <= 15;
    end else begin
        lfsr <= {lfsr[30:0], lfsr[31]^lfsr[21]^lfsr[1]^lfsr[0]};
        if (!playing) begin
            if (iStart) begin
                playing <= 1; oState <= 1;
                head <= 0; tail <= 0; len <= 3; dir <= D_RIGHT;
                segx[0] <= 10; segy[0] <= 15;
                segx[1] <= 9;  segy[1] <= 15;
                segx[2] <= 8;  segy[2] <= 15;
                foodx <= 20; foody <= 15;
            end
        end else begin
            if (iDirReq[3] && dir!=D_DOWN)      dir <= D_UP;
            else if (iDirReq[2] && dir!=D_UP)   dir <= D_DOWN;
            else if (iDirReq[1] && dir!=D_RIGHT)dir <= D_LEFT;
            else if (iDirReq[0] && dir!=D_LEFT) dir <= D_RIGHT;
            if (tick) begin
                if (wall_hit || hit_self) begin
                    playing <= 0; oState <= 3;
                end else begin
                    head <= (head==MAXLEN-1)?0:head+1;
                    segx[(head==MAXLEN-1)?0:head+1] <= nx;
                    segy[(head==MAXLEN-1)?0:head+1] <= ny;
                    if (nx==foodx && ny==foody) begin
                        if (len < MAXLEN) len <= len + 1;
                        else begin playing <= 0; oState <= 2; end
                        foodx <= lfsr[5:0]  % GW;
                        foody <= lfsr[12:8] % GH;
                    end else begin
                        tail <= (tail==MAXLEN-1)?0:tail+1;   // old tail drops out of the len window
                    end
                end
            end
        end
    end
end

// render
wire [3:0] px = iCountH[3:0], py = iCountV[3:0];
wire at_food = ((iCountH>>4)==foodx) && ((iCountV>>4)==foody);
wire at_head = ((iCountH>>4)==segx[head]) && ((iCountV>>4)==segy[head]);
wire body_px = (px>=1 && px<=14) && (py>=1 && py<=14);

always @(*) begin
    oRed = 0; oGreen = 0; oBlue = 0;
    if (iActive) begin
        if (at_food && body_px)      oRed = 8'hFF;
        else if (at_head && body_px) oGreen = 8'hFF;
        else if (is_body && body_px) oGreen = 8'h90;
        if (!playing && oState==3) oRed = oRed | 8'h18;
        if (!playing && oState==2) oGreen = oGreen | 8'h18;
    end
end
endmodule
