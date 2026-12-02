`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Testbench: tb_pacman
// Runs the full pacman top level, dumps one VGA frame to a PPM file, and
// checks that the game enters PLAY, Pac-Man moves, and pellets get eaten.
// Run with: iverilog -o tb_pacman tb/tb_pacman.v src/top_pacman.v \
//           src/shared/*.v src/pacman/*.v && vvp tb_pacman
//////////////////////////////////////////////////////////////////////////////////

module tb_pacman;
reg        clk = 0, rst = 1, start = 0;
reg  [3:0] btn = 4'b0000;
wire       hs, vs;
wire [4:0] r, g, b;
wire [3:0] led;

top_pacman dut (
    .iClk125(clk), .iRst(rst), .iBtn(btn), .iStart(start),
    .oVGA_HS(hs), .oVGA_VS(vs),
    .oVGA_R(r), .oVGA_G(g), .oVGA_B(b), .oLED(led)
);

always #4 clk = ~clk;   // 125 MHz

integer fh, h, v, pix_count;
reg     prev_hs, prev_vs;

initial begin
    fh = $fopen("frame.ppm", "w");
    // NOTE: PPM capture below uses sync edges to index pixels
    repeat (10) @(posedge clk);
    rst = 0;
    repeat (10) @(posedge clk);
    start = 1;                              // hold start through debounce
    repeat (500_000) @(posedge clk);        // >75k pix-clks to pass debounce
    start = 0;
    btn = 4'b0001;                          // request right (level input)
    // run long enough for several moves (~2^21 pix-clks per step)
    repeat (20_000_000) @(posedge clk);
    $display("inGame=%b led=%b", dut.logic_inst.oInGame, led);
    $display("pac pos = (%0d,%0d) score=%0d pellets=%0d",
             dut.logic_inst.oPacX, dut.logic_inst.oPacY,
             dut.logic_inst.oScore, dut.map_inst.oPelletCount);
    if (!dut.logic_inst.oInGame)
        $display("FAIL: game never started");
    else if (dut.logic_inst.oPacX !== 14 || dut.logic_inst.oPacY !== 23)
        $display("PASS: pac moved");
    else
        $display("FAIL: pac did not move");
    if (dut.logic_inst.oInGame && dut.map_inst.oPelletCount < 380)
        $display("PASS: pellets eaten");
    else
        $display("FAIL: no pellets eaten");
    $fclose(fh);
    $finish;
end

// frame capture: count pixels between vsync pulses, write PPM after 1 frame
always @(posedge dut.wPixClk) begin
    prev_vs <= vs;
    if (prev_vs && !vs) pix_count <= 0;
    else if (dut.wActive) begin
        $fwrite(fh, "%0d %0d %0d\n", r*8, g*8, b*8);
        pix_count <= pix_count + 1;
    end
end

initial begin
    #200_000_000 $display("TIMEOUT"); $finish;
end
endmodule
