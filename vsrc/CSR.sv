/**********************************
* Control State Registers
**********************************/
module CSR #(ADDR_WIDTH = 3, DATA_WIDTH = 32) (
  input clk, rst, is_ecall,
  input [DATA_WIDTH-1:0] pc,
  input [DATA_WIDTH-1:0] wdata,
  input [ADDR_WIDTH-1:0] waddr,
  input [ADDR_WIDTH-1:0] raddr,
  input wen,

  output [DATA_WIDTH-1:0] rdata
);

//--------------------------------------------------
// csrf[0]&[1]: mcycle & mcycleh
// csrf[2]:     mvendorid
// csrf[3]:     marchid
// csrf[4]:     mtvec
// csrf[5]:     mepc
// csrf[6]:     mstatus
// csrf[7]:     mcause
//--------------------------------------------------
  logic [DATA_WIDTH-1:0] csrf [2**ADDR_WIDTH-1:0];
  always_ff @(posedge clk) begin
    if (rst) begin
      csrf[0] <= 0;
      csrf[1] <= 0;
      csrf[2] <= 32'h79737978;      // "ysyx"
      csrf[3] <= 32'h017effda;      // "25100250"
      csrf[4] <= 0;
      csrf[5] <= 0;
      csrf[6] <= 0;
      csrf[7] <= 0;
    end
    else if (wen) begin
      csrf[waddr] <= wdata;
    end
    else if (is_ecall) begin
      csrf[5] <= pc;
      csrf[6] <= 32'h1800;
      csrf[7] <= 32'hb;            // ECALL cause code is 11
    end
    else begin
      csrf[0] <= csrf[0] + 1;      // mcycle increments every cycle
      if (csrf[0] == 32'hffffffff)
        csrf[1] <= csrf[1] + 1;    // mcycleh increments whe mcycle overflow
    end
  end
  assign rdata = csrf[raddr];
endmodule
