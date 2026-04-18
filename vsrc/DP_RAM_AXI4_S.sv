/*******************************************************
* Dual Port RAM with AXI4-Lite Subordinate Interface
* 1) DP RAM is implemented with blcok RAM on Nexys4
* 1) AXI4-Lite protocol based on FSM
* 2) Subordinate wait for VALID before asserting READY
* NOTICE: RRESP is always OKAY
*******************************************************/
module DP_RAM_AXI4_S
import soc_params::*;
(
  // Global clock and reset
  input                    ACLK, ARESETn,
  axi4_if.subordinate_lite axi_s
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
  assign axi_s.bresp = RESP_OKAY;

//--------------------------------------------------
// State definitions: seperate read and write states
//--------------------------------------------------
  typedef enum logic [1:0] {R_IDLE, R_RADDR, R_RDATA} r_state_type;
  typedef enum logic [2:0] {W_IDLE, W_WADDR, W_WDATA, W_WADDR_WDATA, W_WRESP} w_state_type;
  r_state_type r_current_state, r_next_state;
  w_state_type w_current_state, w_next_state;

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
// Write operation
// 1) the subordinate waits for AWVALID before asserting AWREADY
// 2) the subordinate waits for WVALID before asserting WREADY
// 3) the subordinate must wait for AWVALID, AWREADY, WVALID and WREADY before asserting BVALID
//--------------------------------------------------
  logic [DWIDTH-1:0] wdata, reg_wdata;
  logic [DWIDTH/8-1:0] wstrb, reg_wstrb;
  logic [AWIDTH-1:0] awaddr, reg_awaddr;
  logic [2:0] awprot, reg_awprot;
  logic waddr_flag, wdata_flag;
  logic reg_waddr_flag, reg_wdata_flag;
  always_ff @(posedge ACLK) begin
    if (!ARESETn) begin
      w_current_state <= W_IDLE;
      reg_wdata       <= 'h0;
      reg_wstrb       <= 'hf;
      reg_awaddr      <= 'h0;
      reg_awprot      <= INSTR_PROT;
      reg_wdata_flag  <= 1'b0;
      reg_waddr_flag  <= 1'b0;
    end else begin
      w_current_state <= w_next_state;
      reg_wdata       <= wdata;
      reg_wstrb       <= wstrb;
      reg_awaddr      <= awaddr;
      reg_awprot      <= awprot;
      reg_wdata_flag  <= wdata_flag;
      reg_waddr_flag  <= waddr_flag;
    end
  end

  logic mem_wen;  // mem write enable
  always_comb begin
    w_next_state = w_current_state;
    axi_s.awready = 1'b0;
    axi_s.wready  = 1'b0;
    axi_s.bvalid  = 1'b0;
    awaddr       = reg_awaddr;
    awprot       = reg_awprot;
    wdata        = reg_wdata;
    wstrb        = reg_wstrb;
    wdata_flag   = reg_wdata_flag;
    waddr_flag   = reg_waddr_flag;
    mem_wen      = 1'b0;
    case (w_current_state)
      W_IDLE: begin
        {wdata_flag, waddr_flag} = 2'b00;
        case ({axi_s.awvalid, axi_s.wvalid})
          2'b01: w_next_state = W_WDATA;
          2'b10: w_next_state = W_WADDR;
          2'b11: w_next_state = W_WADDR_WDATA;
          default: w_next_state = W_IDLE;
        endcase
      end
      W_WADDR: begin
        axi_s.awready = 1'b1;      // assert AWREADY because AWVALID is already asserted
        awaddr        = axi_s.awaddr;  // latch AWADDR and AWPROT
        awprot        = axi_s.awprot;
        waddr_flag = 1'b1;      // assert waddr_flag, indicating already visit W_WADDR
        if (wdata_flag)    w_next_state = W_WRESP;  // already been to W_WDATA state
        else if (axi_s.wvalid) w_next_state = W_WDATA;
        else               w_next_state = W_WADDR;
      end
      W_WDATA: begin
        axi_s.wready = 1'b1;      // assert AWREADY because AWVALID is already asserted
        wdata        = axi_s.wdata;   // latch WDATA and WSTRB
        wstrb        = axi_s.wstrb;
        wdata_flag = 1'b1;      // assert wdata_flag, indicating already visit W_WDATA
        if (waddr_flag)     w_next_state = W_WRESP;  // already been to W_WADDR state
        else if (axi_s.awvalid) w_next_state = W_WADDR;
        else                w_next_state = W_WDATA;
      end
      W_WADDR_WDATA: begin
        axi_s.awready = 1'b1;
        awaddr        = axi_s.awaddr;
        awprot        = axi_s.awprot;
        waddr_flag    = 1'b1;
        axi_s.wready  = 1'b1;
        wdata         = axi_s.wdata;
        wstrb         = axi_s.wstrb;
        wdata_flag    = 1'b1;
        w_next_state  = W_WRESP; // Write data and addr are ready, goto response state
      end
      W_WRESP: begin
        axi_s.bvalid = mem_valid_wr;
        mem_wen  = ~mem_valid_wr;        // perform mem write
        if (axi_s.bready && axi_s.bvalid) w_next_state = W_IDLE;  // B transaction is done
      end
      default: ;
    endcase
  end
  // BVALID is asserted one clocl cycle after entering W_WRESP
  // Because mem write is synchronous
  logic mem_valid_wr;
  always_ff @(posedge ACLK) begin
    if (!ARESETn) mem_valid_wr <= 1'b0;
    else  mem_valid_wr <= (w_current_state == W_WRESP) ? 1'b1 : 1'b0;
  end


//--------------------------------------------------
// Block RAM on Nexys4 as main RAM
//--------------------------------------------------
  //(* ram_style = "block" *) logic [31:0] block_mem [0:MRAM_DEPTH -1];
  logic [DWIDTH-1:0] block_mem [0:MRAM_DEPTH -1]; // 256 KB

//--------------------------------------------------
// RAM read operation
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

//--------------------------------------------------
// RAM write operation
//--------------------------------------------------
/* verilator lint_off UNUSEDSIGNAL */
  logic [AWIDTH-1:0] wr_pa;           // physical address
/* verilator lint_on UNUSEDSIGNAL */
  integer i;
  assign wr_pa = (awaddr - MRAM_BASE) >> 2;
  always_ff @(posedge ACLK) begin
    if (ARESETn && mem_wen) begin
      //pmem_write(awaddr, wdata, {{28{1'b0}}, wstrb});
      for (i = 0; i < 4; i++) begin
        if (wstrb[i]) // wdata is aligned in LSU
          block_mem[wr_pa][8*i +: 8] <= wdata[8*i +: 8];
      end
    end
  end

endmodule
