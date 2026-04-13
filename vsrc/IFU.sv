/******************************
* Instruction Fetch Unit:
* 1) fecth instruction from IMem
* 2) Stall fetching instructions before store and load are done
******************************/
module IFU
//#(parameter RAND_DELAY = 0)
(
  input [31:0]        pc,
  input [31:0]        next_pc,
  input [3:0]         mem_op,          // mem operation ID
  input               rst, clk,
  input               load_done,       // load (axi write) is done

  output              error,
  output logic [31:0] instr,
  output logic        valid_instr,
  axi4_if.read_manager_lite axi_m_ifu
);

  localparam SW  = 4'b1101;
  localparam SH  = 4'b1110;
  localparam SB  = 4'b1111;

//--------------------------------------------------
// AXI4-Lite manager input signals
//--------------------------------------------------
  logic        rreq;
  logic [31:0] araddr;
  logic [2:0]  arprot;
  always_ff @(posedge clk) begin
    if (rst) rreq <= 1'b1;
    else if (next_pc != pc)
      rreq <= 1'b1;
    else
      rreq <= 1'b0;
  end
  localparam INSTR_PROT = 3'b100;
  //assign rreq   = 1'b1;       // IFU is alwasy reading, the action is controled by pc
  assign araddr = pc;
  assign arprot = INSTR_PROT; // IFU only fetches instructions from mem

//--------------------------------------------------
// AXI4-Lite manager interface instantiation
//--------------------------------------------------
  AXI4_LITE_M #(
	  .WIDTH (32),
	  .ADDR_W(32)
  ) u0_ifu_axi4_manager (
    // General read related inputs and outpus
    .ACLK     (clk),
    .ARESETn  (!rst),
    .M_IRREQ  (rreq),
    .M_IARADDR(araddr),
    .M_IARPROT(arprot),
    .M_ORDATA (instr),
    .M_ORERROR(error),
    // Deassert every write related in/output
    .M_IAWREQ (0),
    .M_IWREQ  (0),
    .M_IAWADDR(0),
    .M_IWDATA (0),
    .M_IWSTRB (0),
    .M_IAWPROT(0),
    /* verilator lint_off PINCONNECTEMPTY */
    .M_OWERROR(),
    /* verilator lint_on PINCONNECTEMPTY */
    // AR channel
    .M_ARREADY(axi_m_ifu.arready),
    .M_ARVALID(axi_m_ifu.arvalid),
    .M_ARADDR (axi_m_ifu.araddr),
    .M_ARPROT (axi_m_ifu.arprot),
    // R channel
    .M_RDATA  (axi_m_ifu.rdata),
    .M_RRESP  (axi_m_ifu.rresp),
    .M_RVALID (axi_m_ifu.rvalid),
    .M_RREADY (axi_m_ifu.rready),
    // AW, W and B channels are disabled in IFU
    .M_AWREADY(0),
    /* verilator lint_off PINCONNECTEMPTY */
    .M_AWVALID(),
    .M_AWADDR (),
    .M_AWPROT (),
    /* verilator lint_on PINCONNECTEMPTY */

    .M_WREADY (0),
    /* verilator lint_off PINCONNECTEMPTY */
    .M_WVALID (),
    .M_WDATA  (),
    .M_WSTRB  (),
    /* verilator lint_on PINCONNECTEMPTY */

    .M_BRESP  (0),
    .M_BVALID (0),
    /* verilator lint_off PINCONNECTEMPTY */
    .M_BREADY ()
    /* verilator lint_on PINCONNECTEMPTY */
  );

//--------------------------------------------------
// valid_instr flag logic
//--------------------------------------------------
  logic valid_instr_flag;       // indicates a valid instruction during a stable PC (for load)
  always_ff @(posedge clk) begin
    if (rst)
      valid_instr_flag <= 1'b0;
    else if (axi_m_ifu.rready && axi_m_ifu.rvalid && (next_pc == pc))
      valid_instr_flag <= 1'b1; // After AXI read transaction and pc is not changing
    else if (next_pc != pc)
      valid_instr_flag <= 1'b0; // pc is about to change
  end

  logic valid_instr_store;      // indicates the instr is valid before store transaction is done
  always_ff @(posedge clk) begin
    if (rst)
      valid_instr_store <= 1'b0;
    else if (load_done)
      valid_instr_store <= 1'b0; // deassert valid after load transaction is done
    else if (valid_instr && (mem_op == SB || mem_op == SH || mem_op == SW))
      valid_instr_store <= 1'b1; // assert store valid when a store starts
  end

  assign valid_instr = (axi_m_ifu.rready && axi_m_ifu.rvalid) || valid_instr_flag || valid_instr_store;

endmodule
