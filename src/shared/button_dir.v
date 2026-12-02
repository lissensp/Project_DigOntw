`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: button_dir
// Description: Debounces a push button and produces a level + a single-clock
//              pulse on each press. Debounce window ~2.6 ms @ 25 MHz.
//////////////////////////////////////////////////////////////////////////////////

module button_dir #(
    parameter CLK_FREQ = 25_000_000,
    parameter DEB_MS   = 3,
    parameter LIM      = (CLK_FREQ / 1000) * DEB_MS,
    parameter N        = $clog2(LIM)
) (
    input  wire iClk,
    input  wire iRst,
    input  wire iBtn,
    output reg  oLevel,
    output reg  oPulse
);
reg  [N-1:0] rCnt;
reg          rSync0, rSync1;

always @(posedge iClk) begin
    rSync0 <= iBtn;
    rSync1 <= rSync0;
end

always @(posedge iClk) begin
    if (iRst) begin
        rCnt   <= 0;
        oLevel <= 0;
        oPulse <= 0;
    end else begin
        oPulse <= 0;
        if (rSync1 != oLevel) begin
            if (rCnt == LIM - 1) begin
                rCnt   <= 0;
                oLevel <= rSync1;
                oPulse <= rSync1;   // pulse only on press edge
            end else begin
                rCnt <= rCnt + 1;
            end
        end else begin
            rCnt <= 0;
        end
    end
end
endmodule
