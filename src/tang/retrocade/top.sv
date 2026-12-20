/*
    top.sv - atarist on Papilio Retrocade toplevel

    This top level implements the variant for the Papilio Retrocade
    (GW2A-LV18PG256C8/I7 + ESP32-S3 SPI Companion + external 16-bit MiSTer SDRAM)

    Differences from tang/nano20k/top.sv:
     - No BL616 / M0S Dock: single SPI companion via pmod_companion_*
     - External 16-bit MiSTer SDRAM (not internal 32-bit GW2AR SDRAM), driven by
       upstream's tang/primer25k/sdram.v with the buses sliced to 16 bits
     - Full 13-bit SDRAM address (no truncation)
     - No physical reset/user buttons (tied 0 internally)
     - No DB9 joystick ports (io/spare tied to 6'b111111 internally)
     - No MIDI hardware
     - No BL616 UART passthrough
*/

`define GOWIN

module top(
  input         clk,

  output        ws2812,

  // ESP32-S3 SuperMini SPI companion
  input         pmod_companion_clk,   // SPI CLK from ESP32 (GPIO12)
  input         pmod_companion_ss,    // SPI CS# from ESP32 (GPIO10, active low)
  output        pmod_companion_dout,  // MISO: FPGA to ESP32 (GPIO3)
  input         pmod_companion_din,   // MOSI: ESP32 to FPGA (GPIO11)
  output        pmod_companion_intn,  // IRQ: FPGA to ESP32 (GPIO9, active low)

  // SPI flash interface (MSPI pins, use_mspi_as_gpio=1 required)
  output        mspi_cs,
  output        mspi_clk,
  inout         mspi_di,
  inout         mspi_hold,
  inout         mspi_wp,
  inout         mspi_do,

  // External 16-bit MiSTer SDRAM module on 40-pin port
  output        O_sdram_clk,
  output        O_sdram_cs_n,
  output        O_sdram_cas_n,
  output        O_sdram_ras_n,
  output        O_sdram_wen_n,
  inout [15:0]  IO_sdram_dq,
  output [12:0] O_sdram_addr,
  output [1:0]  O_sdram_ba,
  output [1:0]  O_sdram_dqm,

  // SD card slot
  output        sd_clk,
  inout         sd_cmd,     // MOSI
  inout [3:0]   sd_dat,     // 0: MISO

  // HDMI / TMDS
  output        tmds_clk_n,
  output        tmds_clk_p,
  output [2:0]  tmds_d_n,
  output [2:0]  tmds_d_p
);

wire clk32;
wire flash_clk;
wire pll_lock_hdmi;
wire pll_lock_flash;
wire pll_lock = pll_lock_hdmi && pll_lock_flash;
wire por = !pll_lock;

// Direct wiring: single ESP32-S3 companion, no BL616/M0S mux needed
wire spi_io_dout;
wire spi_intn;

assign pmod_companion_dout = spi_io_dout;
assign pmod_companion_intn = spi_intn;

wire spi_io_din = pmod_companion_din;
wire spi_io_ss  = pmod_companion_ss;
wire spi_io_clk = pmod_companion_clk;

wire [15:0] audio [2];
wire        vreset;
wire [1:0]  vmode;
wire [1:0]  screen;

wire [5:0]  r;
wire [5:0]  g;
wire [5:0]  b;

// Upstream's own SDRAM controller (tang/primer25k/sdram.v) has 32 data bits and
// 4 byte masks, of which the MiSTer SDRAM uses 16 and 2. Same as primer25k/top.sv.
// The module's clock enable output is left unconnected and has no pin: the working
// C64 port does the same (chip select is on L14 there; the v1.5 schematic and
// README name T9 and B14, but T9 gave no HDMI on the bench, Aug 8 2026).
wire [31:0] sdram_dq;
assign IO_sdram_dq = sdram_dq[15:0];
wire [3:0]  sdram_dqm;
assign O_sdram_dqm = sdram_dqm[1:0];

// TOS images: flash byte $300000-$3FFFFF (3'b011). FPGA Companion erases $100000-$2FFFFF
// when it writes a core and the Loader's /fpga-update erases $000000-$1FFFFF, so
// upstream's $100000 would be wiped on every core load.
misterynano #(.TOS_FLASH_BASE(3'b011)) misterynano (
  // No physical buttons on Retrocade — tie inactive
  .reset ( 1'b0 ),
  .user  ( 1'b0 ),

  // clock and power-on reset
  .clk32     ( clk32     ),
  .flash_clk ( flash_clk ),
  .por       ( por       ),

  // No bar LEDs on Retrocade — leave unconnected
  .leds_n ( ),
  .ws2812 ( ws2812 ),

  // SPI flash (TOS ROM storage)
  .mspi_cs   ( mspi_cs   ),
  .mspi_di   ( mspi_di   ),
  .mspi_hold ( mspi_hold ),
  .mspi_wp   ( mspi_wp   ),
  .mspi_do   ( mspi_do   ),

  // External 16-bit SDRAM (upstream controller)
  .sdram_clk   ( O_sdram_clk   ),
  .sdram_cke   (               ),
  .sdram_cs_n  ( O_sdram_cs_n  ),
  .sdram_cas_n ( O_sdram_cas_n ),
  .sdram_ras_n ( O_sdram_ras_n ),
  .sdram_wen_n ( O_sdram_wen_n ),
  .sdram_dq    ( sdram_dq      ),
  .sdram_addr  ( O_sdram_addr  ),
  .sdram_ba    ( O_sdram_ba    ),
  .sdram_dqm   ( sdram_dqm     ),

  // No DB9 joystick ports — tie inactive (all buttons released = high)
  .io    ( 6'b111111 ),
  .spare ( 6'b111111 ),

  // MCU SPI interface
  .mcu_sclk ( spi_io_clk  ),
  .mcu_csn  ( spi_io_ss   ),
  .mcu_miso ( spi_io_dout ),
  .mcu_mosi ( spi_io_din  ),
  .mcu_intn ( spi_intn    ),

  // Parallel port — unconnected
  // .parallel_strobe_oe, .parallel_strobe_in, etc. use defaults

  // No MIDI hardware on Retrocade
  .midi_in  ( 1'b1 ),   // idle/high
  .midi_out (      ),

  // SD card slot
  .sd_clk ( sd_clk ),
  .sd_cmd ( sd_cmd ),
  .sd_dat ( sd_dat ),

  .vreset ( vreset ),
  .vmode  ( vmode  ),
  .screen ( screen ),

  // LCD outputs unused (HDMI only on Retrocade)
  .lcd_clk  ( ),
  .lcd_hs_n ( ),
  .lcd_vs_n ( ),
  .lcd_de   ( ),
  .lcd_r    ( r ),
  .lcd_g    ( g ),
  .lcd_b    ( b ),

  .audio ( audio )
);

wire clk_pixel_x5;
wire clk_pixel;

pll_160m pll_hdmi (
    .clkout ( clk_pixel_x5 ),
    .lock   ( pll_lock_hdmi ),
    .clkin  ( clk )
);

flash_pll pll_flash (
    .clkout  ( flash_clk    ),   // 100 MHz
    .clkoutp ( mspi_clk     ),   // 100 MHz phase-shifted (mspi clock)
    .lock    ( pll_lock_flash ),
    .clkin   ( clk )
);

Gowin_CLKDIV clk_div_5 (
    .hclkin ( clk_pixel_x5  ),
    .resetn ( pll_lock_hdmi ),
    .clkout ( clk_pixel     )
);

assign clk32 = clk_pixel;   // 32 MHz system clock is the pixel clock

video2hdmi #(.PIXEL_CLOCK(32_000_000)) video2hdmi (
    .clk_pixel_x5 ( clk_pixel_x5 ),
    .clk_pixel    ( clk_pixel    ),

    .vreset ( vreset ),
    .vmode  ( vmode  ),
    .screen ( screen ),

    .r( r ),
    .g( g ),
    .b( b ),
    .audio ( audio ),

    .tmds_clk_n ( tmds_clk_n ),
    .tmds_clk_p ( tmds_clk_p ),
    .tmds_d_n   ( tmds_d_n   ),
    .tmds_d_p   ( tmds_d_p   )
);

endmodule

// To match emacs with gw_ide default
// Local Variables:
// tab-width: 4
// End:
