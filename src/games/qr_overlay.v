`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: qr_overlay
// Description: QR code overlay for the game-store auth flow.
//              33x33 module QR bitmap (v3-ish, fits verification URLs) stored
//              in a RAM written by the PS one byte at a time over AXI GPIO:
//                ch1[7:0]  = data byte
//                ch2[6:0]  = byte address, ch2[7] = write strobe
//                ch2[8]    = show/hide overlay
//              Renderer draws it centred, 6 px per module, on iShow.
//////////////////////////////////////////////////////////////////////////////////

module qr_overlay #(
    parameter QW      = 33,               // modules per side
    parameter NBYTES  = 137,              // ceil(33*33/8)
    parameter SCALE   = 6,                // px per module
    parameter X_OFF   = (640 - 33*6) / 2,
    parameter Y_OFF   = (480 - 33*6) / 2
) (
    input  wire        iClk,
    input  wire        iRst,
    input  wire [7:0]  iWData,
    input  wire [8:0]  iWCtrl,            // {show, we, addr[6:0]}
    input  wire [9:0]  iCountH,
    input  wire [9:0]  iCountV,
    input  wire        iActive,
    output reg         oOnQr,             // current pixel inside QR area
    output reg         oQrBit             // pixel value (1=dark module)
);
reg [7:0] ram [0:NBYTES-1];
integer i;
initial for (i = 0; i < NBYTES; i = i + 1) ram[i] = 0;

always @(posedge iClk)
    if (iWCtrl[7]) ram[iWCtrl[6:0]] <= iWData;

wire [9:0] qx = iCountH - X_OFF;
wire [9:0] qy = iCountV - Y_OFF;
wire in_qr = iActive && iWCtrl[8]
        && iCountH >= X_OFF && iCountH < X_OFF + QW*SCALE
        && iCountV >= Y_OFF && iCountV < Y_OFF + QW*SCALE;

wire [5:0] mx = qx / SCALE;
wire [5:0] my = qy / SCALE;
wire [10:0] bitpos = my * QW + mx;

always @(*) begin
    oOnQr = in_qr;
    oQrBit = in_qr && ram[bitpos >> 3][7 - (bitpos & 7)];
end
endmodule
