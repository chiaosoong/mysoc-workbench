/*******************************************************
* Boot ROM with AXI4-Lite Read-Only Subordinate Interface
* 1) ROM is based on Nexys4 block RAM
* 1) AXI4-Lite protocol based on FSM
* 2) Subordinate wait for VALID before asserting READY
* NOTICE: RRESP is always OKAY
*******************************************************/
module BOOT_ROM_AXI4_S
import soc_params::*;
(
  // Global clock and reset
  input                         ACLK, ARESETn,
  axi4_if.read_subordinate_lite axi_s
);

//--------------------------------------------------
// Parameters: response and protection types
//--------------------------------------------------
  localparam RESP_OKAY   = 2'b00;
/* verilator lint_off UNUSEDPARAM */
  localparam RESP_EXOKAY = 2'b01;
  localparam RESP_SLVERR = 2'b10;
  localparam RESP_DECERR = 2'b11;

  localparam DATA_PROT  = 3'b000;
/* verilator lint_on UNUSEDPARAM */
  localparam INSTR_PROT = 3'b100;

//--------------------------------------------------
// NOTICE: response signals are always OKAY
//--------------------------------------------------
  assign axi_s.rresp = RESP_OKAY;

//--------------------------------------------------
// State definitions: read only for ROM
//--------------------------------------------------
  typedef enum logic [1:0] {R_IDLE, R_RADDR, R_RDATA} r_state_type;
  r_state_type r_current_state, r_next_state;

//--------------------------------------------------
// Read operation:
// 1) the subordinate waits for ARVALID to be asserted before asserting ARREADY
// 2) the subordinate must wait for ARVALID and ARREADY to be asseted before RVALID
//--------------------------------------------------
  logic [2:0] arprot, reg_arprot;
  logic [AWIDTH-1:0] araddr, reg_araddr;
  always_ff @(posedge ACLK) begin
    if (!ARESETn) begin
      r_current_state <= R_IDLE;
      reg_arprot      <= INSTR_PROT;   // instruction
      reg_araddr      <= 'h0;          // reset to start paddr
    end else begin
      r_current_state <= r_next_state;
      reg_arprot      <= arprot;
      reg_araddr      <= araddr;
    end
  end

  logic mem_ren;  // mem read enable
  always_comb begin
    r_next_state = r_current_state;
    araddr       = reg_araddr;
    arprot       = reg_arprot;
    mem_ren      = 1'b0;
    axi_s.arready = 1'b0;
    axi_s.rvalid  = 1'b0;
    case (r_current_state)
      R_IDLE: begin
        if (axi_s.arvalid)  r_next_state = R_RADDR;
      end
      R_RADDR: begin
        araddr       = axi_s.araddr;   // latch ARADDR and ARPROT
        arprot       = axi_s.arprot;
        axi_s.arready = 1'b1;          // assert ARREADY after ARVALID
        r_next_state = R_RDATA; // read address transaction is done
      end
      R_RDATA: begin
        mem_ren  = ~mem_valid_rd;        // perform mem read
        axi_s.rvalid = mem_valid_rd;
        if (axi_s.rready && axi_s.rvalid) r_next_state = R_IDLE; // read data (R) trasaction over
      end
      default: ;
    endcase
  end
  // RVALID is asserted one clocl cycle after entering R_RDATA
  // Because mem read is synchronous
  logic mem_valid_rd;
  always_ff @(posedge ACLK) begin
    if (!ARESETn) mem_valid_rd <= 1'b0;
    else  mem_valid_rd <= (r_current_state == R_RDATA) ? 1'b1 : 1'b0;
  end

//--------------------------------------------------
// Block RAM on Nexys4 as boot ROM
//--------------------------------------------------
  //(* ram_style = "block" *) logic [31:0] boot_rom [0:BROM_DEPTH -1];
  logic [DWIDTH-1:0] boot_rom [0:BROM_DEPTH -1]; // 256 KB

//--------------------------------------------------
// ROM read operation
//--------------------------------------------------
/* verilator lint_off UNUSEDSIGNAL */
  logic [AWIDTH-1:0] rd_pa;            // physical address
/* verilator lint_on UNUSEDSIGNAL */
  assign rd_pa = (araddr - MRAM_BASE) >> 2;
  always_ff @(posedge ACLK) begin
    if (!ARESETn)  axi_s.rdata <= NOP; // NOP = addi x0,x0,0
    else if (mem_ren) begin
      axi_s.rdata <= block_mem[rd_pa]; // read from PMEM
    end
  end
endmodule
