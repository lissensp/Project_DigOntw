# Builds the game-store block design + full bitstream (PYNQ-Z2, xc7z020clg400-1).
# Usage: vivado -mode batch -source bd/build_bd.tcl
# Produces: build_store/design_1.bd + out/top_store.bit + out/top_store.hwh

set part "xc7z020clg400-1"
create_project -force store_prj ./store_prj -part $part
set_property board_part tul.com.tw:pynq-z2:part0:1.0 [current_project]

# ---- block design: Zynq PS + dual-channel AXI GPIO ----
create_bd_design design_1
create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 ps7
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 \
    -config {make_external "FIXED_IO, DDR" apply_board_preset "1" Master "Disable" Slave "Disable"} \
    [get_bd_cells ps7]

create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio:2.0 gpio_ctrl
set_property -dict {CONFIG.C_GPIO_WIDTH {32} CONFIG.C_ALL_OUTPUTS {1} \
    CONFIG.C_IS_DUAL {1} CONFIG.C_GPIO2_WIDTH {32} CONFIG.C_ALL_OUTPUTS_2 {1}} \
    [get_bd_cells gpio_ctrl]

apply_bd_automation -rule xilinx.com:bd_rule:axi4 \
    -config {Master "/ps7/M_AXI_GP0" intc_ip "New AXI Interconnect" Clk_xbar "Auto" Clk_slave "Auto" Clk_master "Auto" } \
    [get_bd_intf_pins gpio_ctrl/S_AXI]

make_bd_intf_pins_external [get_bd_intf_pins gpio_ctrl/GPIO]
make_bd_intf_pins_external [get_bd_intf_pins gpio_ctrl/GPIO2]
set_property name gpio_rtl  [get_bd_intf_ports gpio_io_o_0]
set_property name gpio2_rtl [get_bd_intf_ports gpio2_io_o_0]

validate_bd_design
save_bd_design
make_wrapper -files [get_files design_1.bd] -top
add_files -norecurse store_prj/store_prj.srcs/sources_1/bd/design_1/hdl/design_1_wrapper.v

# ---- RTL ----
add_files [glob src/shared/*.v src/pacman/*.v src/games/*.v src/top_store.v]
add_files -fileset constrs_1 [glob constrs/*.xdc]
set_property top top_store [current_fileset]

launch_runs synth_1
wait_on_run synth_1
launch_runs impl_1 -to_step write_bitstream
wait_on_run impl_1

file mkdir out
file copy -force [glob store_prj/store_prj.runs/impl_1/top_store.bit] out/top_store.bit
file copy -force [glob store_prj/store_prj.srcs/sources_1/bd/design_1/hw_handoff/design_1.hwh] out/top_store.hwh
puts "BITSTREAM: out/top_store.bit (+ .hwh for PYNQ overlays)"
