/******************************
* Register File
******************************/
module RegisterFile #(
  parameter DATA_WIDTH = 32,
  parameter ADDR_WIDTH = 8
)(
  input logic                  clk,
  input logic                  rst,
  input logic                  wen,
  input logic [ADDR_WIDTH-1:0] rd_addr,
  input logic [ADDR_WIDTH-1:0] wr_addr,
  input logic [DATA_WIDTH-1:0] wr_data,

  output logic [DATA_WIDTH-1:0] rd_data
);

  logic [DATA_WIDTH-1:0] RF [0:2**ADDR_WIDTH-1];

  always_ff @(posedge clk) begin
    if (rst)
      RF <= '{default: '0};
    else if (wen)
      RF[wr_addr] <= wr_data;
  end

  assign rd_data = RF[rd_addr];

endmodule
