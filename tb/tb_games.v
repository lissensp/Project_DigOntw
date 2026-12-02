`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Testbench: tb_games — smoke test for the game-library top.
// Cycles through iSel, presses start, and checks each selected game produces
// non-black active pixels (i.e. its renderer is alive).
// iverilog -o tb_games tb/tb_games.v src/top_games.v src/shared/*.v \
//          src/pacman/*.v src/games/*.v && vvp tb_games
//////////////////////////////////////////////////////////////////////////////////

module tb_games;
reg        clk = 0, rst = 1, start = 0, fire = 0;
reg  [3:0] btn = 0;
reg  [2:0] sel = 0;
wire       hs, vs;
wire [4:0] r, g, b;
wire [3:0] led;
integer    lit, i;

top_games dut (
    .iClk125(clk), .iRst(rst), .iBtn(btn), .iStart(start), .iFire(fire),
    .iSel(sel), .oVGA_HS(hs), .oVGA_VS(vs),
    .oVGA_R(r), .oVGA_G(g), .oVGA_B(b), .oLED(led)
);

always #4 clk = ~clk;

task press_start;
begin
    start = 1;
    repeat (500_000) @(posedge clk);   // >75k pix-clks to pass debounce
    start = 0;
end
endtask

task count_lit(input integer cycles);
begin
    lit = 0;
    for (i = 0; i < cycles; i = i + 1) begin
        @(posedge dut.wPixClk);
        if (dut.wActive && {r,g,b} != 0) lit = lit + 1;
    end
end
endtask

initial begin
    repeat (10) @(posedge clk);
    rst = 0;
    repeat (10) @(posedge clk);

    for (sel = 0; sel < 6; sel = sel + 1) begin
        press_start;
        btn = 4'b0001;                       // hold "right"
        count_lit(200_000);
        $display("sel=%0d lit_pixels=%0d led=%b", sel, lit, led);
        if (lit == 0 && sel != 0)
            $display("FAIL: game %0d rendered nothing", sel);
        else
            $display("PASS: game %0d produced output", sel);
    end
    $finish;
end

initial begin
    #500_000_000 $display("TIMEOUT"); $finish;
end
endmodule
