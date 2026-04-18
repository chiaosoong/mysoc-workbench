/**********************************
* General Purpose Register:
* 16 32-bit registers
**********************************/
module GPR #(ADDR_WIDTH = 5, DATA_WIDTH = 32) (
  input clk, rst,
  input [DATA_WIDTH-1:0] wdata,
  input [ADDR_WIDTH-1:0] waddr,
  input [ADDR_WIDTH-1:0] raddr1,
  input [ADDR_WIDTH-1:0] raddr2,
  input wen,

  output [DATA_WIDTH-1:0] rdata1,
  output [DATA_WIDTH-1:0] rdata3,
  output [DATA_WIDTH-1:0] rdata2
);
  logic [DATA_WIDTH-1:0] rf [2**ADDR_WIDTH-1:0];
  integer i;
  always_ff @(posedge clk) begin
    if (rst) begin
      for(i = 0; i < 2**ADDR_WIDTH; i++)
        rf[i] <= 0;
    end
    else if (wen) begin
      if (waddr == 0)
        rf[waddr] <= 0;
      else
        rf[waddr] <= wdata;
    end
  end
  assign rdata1 = rf[raddr1];
  assign rdata2 = rf[raddr2];
  assign rdata3 = rf[10]; // Always output a0
endmodule
