`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: raycast_game
// Description: Doom-style raycasting demo ("DOOM-lite"; VARIANT=1 gives the
//              "DUKE 3D-lite" variant: same engine, different map + palette,
//              mirroring how DOOM vs Duke3D share the raycast genre).
//              16x16 map, player pos Q8.8, 160 columns (4 px each).
//              Rays are marched in 1/8-cell steps in a background FSM; column
//              heights land in a LUT the pixel renderer reads.
//////////////////////////////////////////////////////////////////////////////////

module raycast_game #(
    parameter VARIANT = 0                 // 0 = doom, 1 = duke3d
) (
    input  wire        iClk,
    input  wire        iRst,
    input  wire        iStart,
    input  wire [3:0]  iDirReq,           // {up,down,left,right}
    input  wire        iFire,
    input  wire [9:0]  iCountH,
    input  wire [9:0]  iCountV,
    input  wire        iActive,
    output reg  [7:0]  oRed,
    output reg  [7:0]  oGreen,
    output reg  [7:0]  oBlue,
    output reg  [2:0]  oState
);
localparam COLS = 160;

// ---- map ----
reg [15:0] MAP [0:15];
integer mi;
initial begin
    if (VARIANT == 0) begin
        MAP[0]=16'hFFFF; MAP[1]=16'h8001; MAP[2]=16'h8081; MAP[3]=16'h8001;
        MAP[4]=16'h8081; MAP[5]=16'h8001; MAP[6]=16'h8411; MAP[7]=16'h8001;
        MAP[8]=16'h8011; MAP[9]=16'h8081; MAP[10]=16'h8001; MAP[11]=16'h8101;
        MAP[12]=16'h8001; MAP[13]=16'h8041; MAP[14]=16'h8001; MAP[15]=16'hFFFF;
    end else begin
        MAP[0]=16'hFFFF; MAP[1]=16'h9009; MAP[2]=16'h8001; MAP[3]=16'h8109;
        MAP[4]=16'h8001; MAP[5]=16'h8049; MAP[6]=16'h8001; MAP[7]=16'h9001;
        MAP[8]=16'h8001; MAP[9]=16'h8121; MAP[10]=16'h8001; MAP[11]=16'h8081;
        MAP[12]=16'h9001; MAP[13]=16'h8001; MAP[14]=16'h8081; MAP[15]=16'hFFFF;
    end
end
function is_wall(input [3:0] mx, input [3:0] my);
    is_wall = MAP[my][15-mx];
endfunction

// ---- trig LUTs, Q0.8 ----
reg signed [9:0] cost [0:63];
reg signed [9:0] sint [0:63];
initial begin
    cost[0]=256; sint[0]=0;       cost[1]=255; sint[1]=25;
    cost[2]=251; sint[2]=50;      cost[3]=245; sint[3]=74;
    cost[4]=237; sint[4]=98;      cost[5]=226; sint[5]=121;
    cost[6]=213; sint[6]=142;     cost[7]=198; sint[7]=162;
    cost[8]=181; sint[8]=181;     cost[9]=162; sint[9]=198;
    cost[10]=142; sint[10]=213;   cost[11]=121; sint[11]=226;
    cost[12]=98; sint[12]=237;    cost[13]=74; sint[13]=245;
    cost[14]=50; sint[14]=251;    cost[15]=25; sint[15]=255;
    cost[16]=0; sint[16]=256;     cost[17]=-25; sint[17]=255;
    cost[18]=-50; sint[18]=251;   cost[19]=-74; sint[19]=245;
    cost[20]=-98; sint[20]=237;   cost[21]=-121; sint[21]=226;
    cost[22]=-142; sint[22]=213;  cost[23]=-162; sint[23]=198;
    cost[24]=-181; sint[24]=181;  cost[25]=-198; sint[25]=162;
    cost[26]=-213; sint[26]=142;  cost[27]=-226; sint[27]=121;
    cost[28]=-237; sint[28]=98;   cost[29]=-245; sint[29]=74;
    cost[30]=-251; sint[30]=50;   cost[31]=-255; sint[31]=25;
    cost[32]=-256; sint[32]=0;    cost[33]=-255; sint[33]=-25;
    cost[34]=-251; sint[34]=-50;  cost[35]=-245; sint[35]=-74;
    cost[36]=-237; sint[36]=-98;  cost[37]=-226; sint[37]=-121;
    cost[38]=-213; sint[38]=-142; cost[39]=-198; sint[39]=-162;
    cost[40]=-181; sint[40]=-181; cost[41]=-162; sint[41]=-198;
    cost[42]=-142; sint[42]=-213; cost[43]=-121; sint[43]=-226;
    cost[44]=-98; sint[44]=-237;  cost[45]=-74; sint[45]=-245;
    cost[46]=-50; sint[46]=-251;  cost[47]=-25; sint[47]=-255;
    cost[48]=0; sint[48]=-256;    cost[49]=25; sint[49]=-255;
    cost[50]=50; sint[50]=-251;   cost[51]=74; sint[51]=-245;
    cost[52]=98; sint[52]=-237;   cost[53]=121; sint[53]=-226;
    cost[54]=142; sint[54]=-213;  cost[55]=162; sint[55]=-198;
    cost[56]=181; sint[56]=-181;  cost[57]=198; sint[57]=-162;
    cost[58]=213; sint[58]=-142;  cost[59]=226; sint[59]=-121;
    cost[60]=237; sint[60]=-98;   cost[61]=245; sint[61]=-74;
    cost[62]=251; sint[62]=-50;   cost[63]=255; sint[63]=-25;
end

// ---- player state (Q8.8 cells) ----
reg signed [15:0] px, py;       // position
reg [5:0]         ang;          // 0..63
reg               playing;
reg [7:0]         flash;        // muzzle flash counter
reg [19:0]        mdiv;         // movement divider
wire mtick = (mdiv == 20'hFFFFF);
always @(posedge iClk) mdiv <= mdiv + 1;

// ---- column height + side LUT ----
reg [8:0] hgt   [0:COLS-1];
reg       hside [0:COLS-1];     // 0 = NS wall, 1 = EW wall

// ---- ray march FSM ----
localparam R_SETUP=0, R_MARCH=1, R_STORE=2;
reg [1:0]  rfsm;
reg [7:0]  col;
reg signed [15:0] rx, ry;       // march position Q8.8
reg signed [15:0] rdx, rdy;     // ray dir * (1/8 cell) Q8.8 step
reg [7:0]  steps;
reg        side;
reg signed [15:0] camQ;
reg signed [15:0] dist_q;

always @(posedge iClk) begin
    if (iRst) begin
        px <= 16'h0280; py <= 16'h0280;   // (2.5, 2.5)
        ang <= 0; playing <= 0; oState <= 0;
        rfsm <= R_SETUP; col <= 0; flash <= 0;
    end else begin
        if (!playing) begin
            if (iStart) begin
                playing <= 1; oState <= 1;
                px <= 16'h0280; py <= 16'h0280; ang <= 0;
            end
        end else begin
            // controls on movement tick
            if (mtick) begin
                if (iDirReq[1]) ang <= ang - 1;
                if (iDirReq[0]) ang <= ang + 1;
                if (iDirReq[3] && !is_wall((px + (cost[ang]>>>3))>>>8, (py + (sint[ang]>>>3))>>>8)) begin
                    px <= px + (cost[ang]>>>3); py <= py + (sint[ang]>>>3);
                end
                if (iDirReq[2] && !is_wall((px - (cost[ang]>>>3))>>>8, (py - (sint[ang]>>>3))>>>8)) begin
                    px <= px - (cost[ang]>>>3); py <= py - (sint[ang]>>>3);
                end
            end
            if (iFire) flash <= 8'd12;
            else if (flash != 0 && mtick) flash <= flash - 1;
        end

        // background ray march, continuously refreshed
        case (rfsm)
        R_SETUP: begin
            // camQ = (2*col - COLS) * 256 / COLS  -> [-256,256]
            camQ = ((col <<< 1) - COLS) * 256 / COLS;
            // dir = cos/sin(ang); plane = perp(dir)*0.66 (~169/256)
            // ray = dir + plane*cam/256; step = ray/8 (1/8 cell per march)
            rdx = ((cost[ang] <<< 8) + ((-sint[ang]*169)*camQ)/256) >>> 11;
            rdy = ((sint[ang] <<< 8) + (( cost[ang]*169)*camQ)/256) >>> 11;
            rx = px; ry = py; steps <= 0; side <= 0;
            rfsm <= R_MARCH;
        end
        R_MARCH: begin
            rx = rx + rdx;   // blocking: march uses current regs
            ry = ry + rdy;
            if (is_wall(rx[15:8], ry[15:8]) || steps == 255) begin
                // fisheye correction: dist = steps*32 * cos(camAngle)
                // cheap correction: scale by 256 - |camQ|/8
                dist_q = (steps * 32 * (256 - ((camQ<0?-camQ:camQ)>>>3))) >>> 8;
                hgt[col]   <= (dist_q <= 0) ? 9'd480 :
                              ((122880 / dist_q) > 480 ? 9'd480 : 122880/dist_q);
                hside[col] <= (rx[7:0] < 8'd16 || rx[7:0] > 8'd240);
                rfsm <= R_SETUP;
                col <= col + 1;          // wraps at 160 -> need explicit
                if (col == COLS-1) col <= 0;
            end else begin
                steps <= steps + 1;
                side <= (rx[7:0] < ry[7:0]);
            end
        end
        default: rfsm <= R_SETUP;
        endcase
    end
end

// ---- renderer ----
wire [7:0] wcol = iCountH[9:2];          // 4 px per column
wire [8:0] wh   = hgt[wcol];
wire [9:0] top  = (480 - wh) >> 1;
wire       inwall = iCountV >= top && iCountV < top + wh;

always @(*) begin
    oRed = 0; oGreen = 0; oBlue = 0;
    if (iActive) begin
        if (inwall) begin
            // distance shading: darker when far (wh smaller)
            if (VARIANT == 0) begin          // doom: brown/red walls
                oRed   = wh[8:1];
                oGreen = wh[8:3];
            end else begin                   // duke: green/cyan walls
                oGreen = wh[8:1];
                oBlue  = wh[8:3];
            end
            if (hside[wcol]) begin oRed = oRed>>1; oGreen = oGreen>>1; oBlue = oBlue>>1; end
        end else if (iCountV < 240) begin    // ceiling
            oBlue = 8'h20; oRed = 8'h10;
        end else begin                       // floor
            oGreen = 8'h30; oRed = 8'h20;
        end
        if (flash != 0 && wcol > 70 && wcol < 90 && iCountV > 200 && iCountV < 280)
            {oRed,oGreen,oBlue} = 24'hFFFF00;
    end
end
endmodule
