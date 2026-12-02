`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: bubble_game
// Description: Bubble Breaker. 12x10 board of 32px cells, 4 colours.
//              D-pad moves the cursor, iFire pops the connected group (>=2)
//              via an iterative flood fill, gravity collapses the board.
//////////////////////////////////////////////////////////////////////////////////

module bubble_game #(
    parameter BW   = 12,
    parameter BH   = 10,
    parameter CELL = 32,
    parameter X_OFF = 128,
    parameter Y_OFF = 80
) (
    input  wire        iClk,
    input  wire        iRst,
    input  wire        iStart,
    input  wire [3:0]  iDirReq,           // {up,down,left,right} pulse
    input  wire        iFire,
    input  wire [9:0]  iCountH,
    input  wire [9:0]  iCountV,
    input  wire        iActive,
    output reg  [7:0]  oRed,
    output reg  [7:0]  oGreen,
    output reg  [7:0]  oBlue,
    output reg  [2:0]  oState
);
localparam N = BW*BH;          // 120
localparam CW = 4;             // cursor x width
localparam EMPTY = 2'd3;       // sentinel (colours are 0..2) -> use 3 colours + empty
// colours: 0=red 1=green 2=blue, 3=empty

reg [1:0] board [0:N-1];
reg [3:0] curx;
reg [3:0] cury;
reg [15:0] score;
reg [31:0] lfsr;
reg [3:0]  fsm;
reg [6:0]  stack [0:N-1];
reg [6:0]  sp;
reg [7:0]  popped;
reg [6:0]  rcell;
reg [1:0]  col;
reg [3:0]  fx, fy;
reg [3:0]  gi, gj;
reg [6:0]  nidx;
reg        moved;

localparam F_IDLE=0, F_SEED=1, F_CHECK=2, F_FILL=3, F_GRAV=4, F_SHIFT=5, F_DONE=6;

// fully-empty column flags (combinational)
reg [BW-1:0] col_empty;
integer ci, ri;
always @(*) begin
    for (ci = 0; ci < BW; ci = ci + 1) begin
        col_empty[ci] = 1'b1;
        for (ri = 0; ri < BH; ri = ri + 1)
            if (board[ri*BW+ci] != EMPTY) col_empty[ci] = 1'b0;
    end
end

integer i;
always @(posedge iClk) begin
    if (iRst) begin
        fsm <= F_IDLE; oState <= 0; score <= 0; sp <= 0; popped <= 0;
        curx <= 0; cury <= 0; lfsr <= 32'hB0BA; gi <= 0; gj <= 0;
    end else begin
        lfsr <= {lfsr[30:0], lfsr[31]^lfsr[21]^lfsr[1]^lfsr[0]};
        case (fsm)
        F_IDLE: begin
            if (iStart) begin fsm <= F_SEED; gi <= 0; oState <= 1; score <= 0; end
        end
        F_SEED: begin                       // fill board with random colours
            board[gi] <= lfsr[1:0] == 2'd3 ? 2'd0 : lfsr[1:0];
            gi <= gi + 1;
            if (gi == N-1) fsm <= F_CHECK;
        end
        F_CHECK: begin                      // wait for input; cursor moves
            if (iDirReq[1] && curx > 0)      curx <= curx - 1;
            else if (iDirReq[0] && curx < BW-1) curx <= curx + 1;
            else if (iDirReq[3] && cury > 0) cury <= cury - 1;
            else if (iDirReq[2] && cury < BH-1) cury <= cury + 1;
            if (iFire && board[cury*BW+curx] != EMPTY) begin
                col <= board[cury*BW+curx];
                board[cury*BW+curx] <= EMPTY;
                stack[0] <= cury*BW + curx;
                sp <= 1; popped <= 1;
                fsm <= F_FILL;
            end
        end
        F_FILL: begin                       // pop one stack entry per clock
            if (sp == 0) begin
                fsm <= (popped >= 2) ? F_GRAV : F_CHECK; // need >=2 to count
                if (popped < 2)
                    board[stack[0]] <= col;            // undo lone pop
                else
                    score <= score + popped*popped;    // n^2 like classic rules
                gj <= 0;
            end else begin
                rcell = stack[sp-1];
                fx   = rcell % BW;
                fy   = rcell / BW;
                nidx = 0;
                if (fx > 0    && board[fy*BW+fx-1]==col) begin
                    board[fy*BW+fx-1] <= EMPTY; stack[sp-1+nidx] <= fy*BW+fx-1; nidx = nidx+1; end
                if (fx < BW-1 && board[fy*BW+fx+1]==col) begin
                    board[fy*BW+fx+1] <= EMPTY; stack[sp-1+nidx] <= fy*BW+fx+1; nidx = nidx+1; end
                if (fy > 0    && board[(fy-1)*BW+fx]==col) begin
                    board[(fy-1)*BW+fx] <= EMPTY; stack[sp-1+nidx] <= (fy-1)*BW+fx; nidx = nidx+1; end
                if (fy < BH-1 && board[(fy+1)*BW+fx]==col) begin
                    board[(fy+1)*BW+fx] <= EMPTY; stack[sp-1+nidx] <= (fy+1)*BW+fx; nidx = nidx+1; end
                sp     <= sp - 1 + nidx;
                popped <= popped + nidx;
            end
        end
        F_GRAV: begin                       // BH passes; each pass drops every
            moved = 0;                      // bubble one rcell when space below
            for (i = 0; i < N; i = i + 1)
                if (board[i] != EMPTY && i+BW < N && board[i+BW] == EMPTY) begin
                    board[i+BW] <= board[i];
                    board[i]    <= EMPTY;
                    moved = 1;
                end
            gj <= gj + 1;
            if (!moved || gj == BH-1) begin fsm <= F_SHIFT; gj <= 0; end
        end
        F_SHIFT: begin                      // one pass: columns slide left
            moved = 0;                      // into fully empty columns
            for (i = 0; i < N; i = i + 1) begin
                fx = i % BW;
                if (fx > 0 && board[i] != EMPTY && col_empty[fx-1]) begin
                    board[i-1] <= board[i];
                    board[i]   <= EMPTY;
                    moved = 1;
                end
            end
            gj <= gj + 1;
            if (!moved || gj == BW-1) begin
                fsm <= F_CHECK;
                oState <= 1;
                gj <= 0;
            end
        end
        default: fsm <= F_IDLE;
        endcase
        // game over detection (no groups left) is checked in sim; HW keeps playing
        if (iStart && fsm != F_IDLE && fsm != F_SEED) begin
            fsm <= F_IDLE; oState <= 0;
        end
    end
end

// ---- render ----
wire in_board = iActive && iCountH>=X_OFF && iCountH<X_OFF+BW*CELL
                       && iCountV>=Y_OFF && iCountV<Y_OFF+BH*CELL;
wire [3:0] bx = (iCountH - X_OFF) >> 5;
wire [3:0] by = (iCountV - Y_OFF) >> 5;
wire [1:0] bc = in_board ? board[by*BW+bx] : EMPTY;
wire [4:0] px = iCountH[4:0], py = iCountV[4:0];
wire bub = (px>=3 && px<=28) && (py>=3 && py<=28)
        && ((px-15)*(px-15) + (py-15)*(py-15) <= 180);   // circle mask
wire cur = (bx==curx) && (by==cury)
        && (px<3 || px>28 || py<3 || py>28);             // cursor = rcell border

always @(*) begin
    oRed = 0; oGreen = 0; oBlue = 0;
    if (in_board) begin
        if (cur) begin oRed=8'hFF; oGreen=8'hFF; oBlue=8'hFF; end
        else if (bub && bc!=EMPTY) begin
            case (bc)
                2'd0: oRed   = 8'hE0;
                2'd1: oGreen = 8'hC0;
                2'd2: oBlue  = 8'hF0;
            endcase
        end
    end
end
endmodule
