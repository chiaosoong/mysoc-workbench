/******************************
* CLINT Subordinate
******************************/
module CLINT_AXI4_S #(
	parameter WIDTH  = 32,            // data width, # of bits per word	
	parameter ADDR_W = 32             // address width
)(
  // Global clock and reset
  input                    ACLK, ARESETn,

  // *** AR - Read Address Channel ***
  input [ADDR_W-1:0]       S_ARADDR,
  input [2:0]              S_ARPROT,          // 3'b000: Data, 3'b100, Instruction
  input                    S_ARVALID,
  output logic             S_ARREADY,

  // *** R - Read Data Channel ***
  output logic [WIDTH-1:0] S_RDATA,
  output logic [1:0]       S_RRESP,          // 2'b00: OKAY, 2'b01: EXOKAY, 2'b10: SLVERR, 2'b11: DECERR
  output logic             S_RVALID,
  input                    S_RREADY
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
  assign S_RRESP = RESP_OKAY;

//--------------------------------------------------
// State definitions: seperate read and write states
//--------------------------------------------------
  typedef enum logic [1:0] {R_IDLE, R_RADDR, R_RDATA} r_state_type;
  r_state_type r_current_state, r_next_state;

//--------------------------------------------------
// Read operation:
// 1) the subordinate waits for ARVALID to be asserted before asserting ARREADY
// 2) the subordinate must wait for ARVALID and ARREADY to be asseted before RVALID
//--------------------------------------------------
  logic [2:0] arprot, reg_arprot;
  logic [ADDR_W-1:0] araddr, reg_araddr;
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
    S_ARREADY    = 1'b0;
    S_RVALID     = 1'b0;
    case (r_current_state)
      R_IDLE: begin
        if (S_ARVALID)  r_next_state = R_RADDR;
      end
      R_RADDR: begin
        araddr    = S_ARADDR;   // latch ARADDR and ARPROT
        arprot    = S_ARPROT;
        S_ARREADY = 1'b1;       // assert ARREADY after ARVALID
        r_next_state = R_RDATA; // read address transaction is done
      end
      R_RDATA: begin
        mem_ren  = ~mem_valid_rd;        // perform mem read
        S_RVALID = mem_valid_rd;
        if (S_RREADY && S_RVALID) r_next_state = R_IDLE; // read data (R) trasaction over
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
// RTC logic
//--------------------------------------------------
    logic [WIDTH-1:0] t0, t1;
    always_ff @(posedge ACLK) begin
      if (!ARESETn) begin
        t0 <= '0;
        t1 <= '0;
      end else begin
        t0 <= t0 + 1'b1;
        if (t0 == 32'hFFFF_FFFF)
          t1 <= t1 + 1'b1;
      end
    end

//--------------------------------------------------
// RTC read operation
//--------------------------------------------------
  localparam RTC0_ADDR = 32'h1000_0004;
  localparam RTC1_ADDR = 32'h1000_0008;
  always_ff @(posedge ACLK) begin
    if (!ARESETn)  S_RDATA <= 32'h0000_0013; // NOP = addi x0,x0,0
    else if (mem_ren) begin
      mtrace_read(araddr);          // Trace mem read
      if (araddr == RTC0_ADDR)
        S_RDATA <= t0;
      else if (araddr == RTC1_ADDR)
        S_RDATA <= t1;
      else begin
        `ifndef SYNTHESIS
          $display("Bad RTC Addr");
        `endif
      end
    end
  end

endmodule
