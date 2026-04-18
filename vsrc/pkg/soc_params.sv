package soc_params;
//--------------------------------------------------
// RISC-V ISA
//--------------------------------------------------
  localparam EBREAK = 32'h0010_0073;
  localparam NOP    = 32'h0000_0013;

  localparam DWIDTH = 32; // data width
  localparam AWIDTH = 32; // address width

//--------------------------------------------------
// Main RAM and boot ROM parameters
//--------------------------------------------------
  localparam MRAM_DEPTH = 32'h0001_0000;  // 2^18 = 256 KB
  localparam BROM_DEPTH = 32'h0000_1000;  // 2^14 = 16 KB

//--------------------------------------------------
// Memory Map
//--------------------------------------------------
  localparam BROM_BASE = 32'h0000_0000; // Boot ROM
  localparam UART_ADDR = 32'h1000_0000; // UART
  localparam MRAM_BASE = 32'h8000_0000; // Main RAM in BRAM
  localparam LED_OUT   = 32'h1000_1000; // LED

endpackage : soc_params
