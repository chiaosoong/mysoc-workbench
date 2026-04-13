/******************************
* UART Subordinate
******************************/
module UART_AXI4_S
import soc_params::*;
(
  // Global clock and reset
  input                    ACLK, ARESETn,
  axi4_if.write_subordinate_lite axi_s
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
  assign axi_s.bresp = RESP_OKAY;

//--------------------------------------------------
// State definitions: only write state in UART
//--------------------------------------------------
  typedef enum logic [2:0] {W_IDLE, W_WADDR, W_WDATA, W_WADDR_WDATA, W_WRESP} w_state_type;
  w_state_type w_current_state, w_next_state;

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
        waddr_flag = 1'b1;
        axi_s.wready = 1'b1;
        wdata        = axi_s.wdata;
        wstrb        = axi_s.wstrb;
        wdata_flag = 1'b1;
        w_next_state = W_WRESP; // Write data and addr are ready, goto response state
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
// UART logic: $write() data
//--------------------------------------------------
  always_ff @(posedge ACLK) begin
    if (ARESETn && mem_wen) begin
      if (awaddr == UART_ADDR) begin
        // synthesis translate_off
        $write("%c", wdata[7:0]);  // print the ASCII data without "\n"
        // synthesis translate_off
      end else begin
        // synthesis translate_off
        $display("Bad UART Addr");
        // synthesis translate_off
      end
    end
  end
endmodule
