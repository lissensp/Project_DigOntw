# Vivado build script — produces a .bit for the PYNQ-Z2 (xc7z020clg400-1).
# Usage: vivado -mode batch -source build.tcl -tclargs [pacman|games]
# Output: out/<top>.bit ready to flash via Vivado HW Manager / JTAG.

set game [lindex $argv 0]
if {$game eq ""} { set game "games" }

set part "xc7z020clg400-1"
set top  [expr {$game eq "pacman" ? "top_pacman" : "top_games"}]

create_project -force build_prj ./build_prj -part $part
set_property board_part tul.com.tw:pynq-z2:part0:1.0 [current_project]

add_files [glob src/shared/*.v src/pacman/*.v]
if {$game ne "pacman"} {
    add_files [glob src/games/*.v]
}
add_files [glob src/top_*.v]
add_files -fileset constrs_1 [glob constrs/*.xdc]
set_property top $top [current_fileset]

launch_runs synth_1
wait_on_run synth_1
launch_runs impl_1 -to_step write_bitstream
wait_on_run impl_1

file mkdir out
file copy -force [glob build_prj/build_prj.runs/impl_1/${top}.bit] out/${top}.bit
puts "BITSTREAM: out/${top}.bit"
