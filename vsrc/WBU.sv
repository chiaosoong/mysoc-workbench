/**********************************
* Write Back Unit:
* Deals with general purpose registers write and read;
**********************************/
module WBU (
  /* verilator lint_off UNUSEDSIGNAL */
  input [4:0] rd, rs1, rs2,
  /* verilator lint_on UNUSEDSIGNAL */
  input gpr_en,
  input [1:0] wr_gpr_sel,
  input clk, rst,
  input valid_mem_data,
  input [31:0] alu_result, mem_data, pc,

  output [31:0] check_code, // Check a0 value
  output [31:0] R_rs1, R_rs2
);
  logic [31:0] wdata;

  localparam ALU  = 2'b00;
  localparam LOAD = 2'b01;
  localparam JUMP = 2'b10;
  always_comb begin
    case (wr_gpr_sel)
      JUMP:  wdata = pc + 4;
      ALU:   wdata = alu_result;
      LOAD:  wdata = mem_data;
      default: wdata = 32'b0;
    endcase
  end

  logic wen;
  assign wen = (wr_gpr_sel == LOAD) ? (gpr_en && valid_mem_data) : gpr_en;
  GPR #(.ADDR_WIDTH(4), .DATA_WIDTH(32))
  u_gpr(
    .clk(clk),
    .rst(rst),
    .wdata(wdata),
    .waddr(rd[3:0]),
    .raddr1(rs1[3:0]),
    .raddr2(rs2[3:0]),
    .wen(wen),
    .rdata1(R_rs1),
    .rdata2(R_rs2),
    .rdata3(check_code)
  );
endmodule
