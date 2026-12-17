//Copyright (C)2014-2024 GOWIN Semiconductor Corporation.
//All rights reserved.
//File Title: Timing Constraints file
//Part Number: GW2A-LV18PG256C8/I7
//Device: GW2A-18
//
// Papilio Retrocade timing constraints for MiSTeryNano (Atari ST/STE)
// Adapted from tang/nano20k/atarist.sdc
create_clock -name clk_hdmi -period 6.25 -waveform {0 3.125} [get_nets {video2hdmi/clk_pixel_x5}] -add
create_clock -name clk_spi -period 10 -waveform {0 5} [get_ports {mspi_clk}] -add
create_clock -name clk_osc -period 37 -waveform {0 18} [get_ports {clk}] -add
create_clock -name clk_32 -period 31 -waveform {0 15} [get_ports {O_sdram_clk}] -add
