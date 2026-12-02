`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: duke_game
// Description: Duke Nukem-lite, platformer variant (Duke Nukem 1/2 style).
//              Side view: player runs/jumps (up=jump), iFire shoots a
//              projectile; static enemies award score when hit.
//////////////////////////////////////////////////////////////////////////////////

module duke_game #(
    parameter MOVE_DIV = 21
) (
    input  wire        iClk,
    input  wire        iRst,
    input  wire        iStart,
    input  wire [3:0]  iDirReq,           // {up(jump),down,left,right}
    input  wire        iFire,
    input  wire [9:0]  iCountH,
    input  wire [9:0]  iCountV,
    input  wire        iActive,
    output reg  [7:0]  oRed,
    output reg  [7:0]  oGreen,
    output reg  [7:0]  oBlue,
    output reg  [2:0]  oState
);
localparam GROUND = 400, LEFT_LIM = 32, RIGHT_LIM = 608;
localparam N_EN = 6;

reg [9:0] duke_x;
reg [9:0] duke_y;                         // top of sprite
reg signed [6:0] vy;
reg        on_ground;
reg        dir_face;                      // 0=left 1=right
reg        playing;
reg [MOVE_DIV-1:0] div;
wire tick = (div == {MOVE_DIV{1'b1}});
always @(posedge iClk) div <= div + 1;

// enemies: x positions on the ground, alive flags
reg [9:0] en_x [0:N_EN-1];
reg [9:0] en_y [0:N_EN-1];
reg       en_alive [0:N_EN-1];
reg [15:0] score;

// projectile
reg        b_on;
reg [9:0]  bx, by;
reg        bdir;

integer e;
always @(posedge iClk) begin
    if (iRst) begin
        playing <= 0; oState <= 0; score <= 0;
        duke_x <= 100; duke_y <= GROUND; vy <= 0; on_ground <= 1;
        b_on <= 0; dir_face <= 1;
        for (e = 0; e < N_EN; e = e + 1) begin
            en_x[e] <= 200 + e*70; en_y[e] <= GROUND; en_alive[e] <= 1;
        end
    end else begin
        if (!playing) begin
            if (iStart) begin
                playing <= 1; oState <= 1; score <= 0;
                duke_x <= 100; duke_y <= GROUND; vy <= 0;
                for (e = 0; e < N_EN; e = e + 1) en_alive[e] <= 1;
            end
        end else if (tick) begin
            // horizontal move
            if (iDirReq[0] && duke_x < RIGHT_LIM) begin duke_x <= duke_x + 3; dir_face <= 1; end
            if (iDirReq[1] && duke_x > LEFT_LIM)  begin duke_x <= duke_x - 3; dir_face <= 0; end
            // jump
            if (iDirReq[3] && on_ground) begin vy <= -12; on_ground <= 0; end
            if (!on_ground) begin
                vy <= vy + 1;                       // gravity
                duke_y <= duke_y + vy;
                if (duke_y + vy >= GROUND) begin duke_y <= GROUND; vy <= 0; on_ground <= 1; end
            end
            // shoot
            if (iFire && !b_on) begin
                b_on <= 1; bdir <= dir_face;
                bx <= duke_x + (dir_face ? 24 : -8);
                by <= duke_y - 16;
            end
            if (b_on) begin
                bx <= bdir ? bx + 8 : bx - 8;
                if (bx > 640 || bx < 4) b_on <= 0;
                for (e = 0; e < N_EN; e = e + 1)
                    if (en_alive[e] && bx+8 >= en_x[e] && bx <= en_x[e]+20
                        && by+8 >= en_y[e]-28 && by <= en_y[e]) begin
                        en_alive[e] <= 0; b_on <= 0; score <= score + 100;
                    end
            end
            // walk into enemy -> lose
            for (e = 0; e < N_EN; e = e + 1)
                if (en_alive[e] && duke_x+16 > en_x[e] && duke_x < en_x[e]+20
                    && duke_y+32 > en_y[e]-28) begin
                    playing <= 0; oState <= 3;
                end
            // all enemies dead -> win
            if (score >= N_EN*100) begin playing <= 0; oState <= 2; end
        end
    end
end

// ---- render ----
wire at_duke = (iCountH >= duke_x && iCountH < duke_x+16
             && iCountV >= duke_y-32 && iCountV < duke_y);
wire at_blt  = b_on && iCountH >= bx && iCountH < bx+8
                  && iCountV >= by && iCountV < by+8;
reg at_en;
integer j;
always @(*) begin
    at_en = 0;
    for (j = 0; j < N_EN; j = j + 1)
        if (en_alive[j] && iCountH >= en_x[j] && iCountH < en_x[j]+20
            && iCountV >= en_y[j]-28 && iCountV < en_y[j]) at_en = 1;
end

always @(*) begin
    oRed = 0; oGreen = 0; oBlue = 0;
    if (iActive) begin
        if (iCountV >= GROUND) begin oGreen = 8'h40; oRed = 8'h30; end  // ground
        else oBlue = 8'h18;                                            // sky
        if (at_duke) begin oRed = 8'h00; oGreen = 8'hC0; oBlue = 8'hFF; end
        if (at_en)   oRed = 8'hFF;
        if (at_blt)  begin oRed = 8'hFF; oGreen = 8'hFF; end
        if (!playing && oState==3) oRed = oRed | 8'h15;
        if (!playing && oState==2) oGreen = oGreen | 8'h15;
    end
end
endmodule
