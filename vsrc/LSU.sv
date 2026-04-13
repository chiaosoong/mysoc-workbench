/**********************************
* Load and Store Unit
**********************************/
module LSU (
  input               clk, rst, valid_instr,
  input [3:0]         mem_op,          // mem operation ID
  input [31:0]        addr,            // both read and write addr are from EXU
  input [31:0]        wdata,

  output logic        werror, rerror,
  output logic [31:0] rdata,
  output logic        valid_mem_data,  // Valid load from DMem
  output logic        load_done,       // load (axi write) is done
  axi4_if.manager_lite axi_m_lsu
);

//--------------------------------------------------
// Load and Store parameters
//--------------------------------------------------
  localparam LW  = 4'b1000;
  localparam LH  = 4'b1001;
  localparam LHU = 4'b1010;
  localparam LBU = 4'b1011;
  localparam LB  = 4'b1100;
  localparam SW  = 4'b1101;
  localparam SH  = 4'b1110;
  localparam SB  = 4'b1111;
 
//--------------------------------------------------
// Read and write request as inputs to AXI4-Lite manager
//--------------------------------------------------
  logic rreq, awreq, wreq;
  logic wreq_flag, rreq_flag;
  always_ff @(posedge clk) begin
    wreq_flag <= 1'b0;
    rreq_flag <= 1'b0;
    if (rst) begin
      wreq_flag <= 1'b0;
      rreq_flag <= 1'b0;
    end else if ((mem_op == SB || mem_op == SH || mem_op == SW) && valid_instr)
      wreq_flag <= 1'b1;
    else if ((mem_op == LB || mem_op == LBU || mem_op == LH || mem_op == LHU || mem_op == LW) && valid_instr)
      rreq_flag <= 1'b1;
  end
  assign rreq = ((mem_op == LB || mem_op == LBU || mem_op == LH || mem_op == LHU || mem_op == LW) && valid_instr) && (!rreq_flag);
  assign wreq = ((mem_op == SB || mem_op == SH || mem_op == SW) && valid_instr) && (!wreq_flag);
  assign awreq = wreq;

//--------------------------------------------------
// Byte-enable realted operations:
// 1) read: generates proper rdata output based on instruction
// 2) write: generates wstrb/mask
//--------------------------------------------------
  logic [3:0]  wstrb;
  logic [31:0] ordata;
  logic [31:0] wdata_aligned;
  logic [31:0] araddr, awaddr;
  logic [2:0]  arprot, awprot;
  always_comb begin
    wstrb = 4'b0;
    rdata = 32'b0;
    wdata_aligned = 'h0;
    case (mem_op)
      LW: rdata = ordata;
      LH: begin
        case (addr[1])
          1'b0: rdata = {{16{ordata[15]}}, ordata[15:0]};
          1'b1: rdata = {{16{ordata[31]}}, ordata[31:16]};
          default: rdata = 0;
        endcase
      end
      LHU: begin
        case (addr[1])
          1'b0: rdata = {{16{1'b0}}, ordata[15:0]};
          1'b1: rdata = {{16{1'b0}}, ordata[31:16]};
          default: rdata = 0;
        endcase
      end
      LB: begin
        case (addr[1:0])
          2'b00: rdata = {{24{ordata[7]}}, ordata[7:0]};
          2'b01: rdata = {{24{ordata[15]}}, ordata[15:8]};
          2'b10: rdata = {{24{ordata[23]}}, ordata[23:16]};
          2'b11: rdata = {{24{ordata[31]}}, ordata[31:24]};
          default: rdata = 0;
        endcase
      end
      LBU: begin
        case (addr[1:0])
          2'b00: rdata = {{24{1'b0}}, ordata[7:0]};
          2'b01: rdata = {{24{1'b0}}, ordata[15:8]};
          2'b10: rdata = {{24{1'b0}}, ordata[23:16]};
          2'b11: rdata = {{24{1'b0}}, ordata[31:24]};
          default: rdata = 0;
        endcase
      end
      SW: begin
        wstrb         = 4'hf;   // mask is 1111
        wdata_aligned = wdata;
      end
      SH: begin
        wdata_aligned = {2{wdata[15:0]}};
        if (awaddr[1] == 1'b0)
          wstrb = 4'h3;   // mask is 0011
        else
          wstrb = 4'hc;   // mask is 1100
      end
      SB:  begin
        wdata_aligned = {4{wdata[7:0]}};
          if (awaddr[1:0] == 2'b00)
          wstrb = 4'h1;   // mask is 0001
        else if (awaddr[1:0] == 2'b01)
          wstrb = 4'h2;   // mask is 0010
        else if (awaddr[1:0] == 2'b10)
          wstrb = 4'h4;   // mask is 0100
        else
          wstrb = 4'h8;   // mask is 1000
      end
      default: ;
    endcase
  end

//--------------------------------------------------
// AXI4-Lite manager input/output signals
//--------------------------------------------------
  localparam DATA_PROT  = 3'b000;
  assign arprot = DATA_PROT; // IFU only loads and stores instructions from mem
  assign awprot = DATA_PROT;
  assign awaddr = addr;
  assign araddr = addr;

//--------------------------------------------------
// AXI4-Lite manager interface instantiation
//--------------------------------------------------
  AXI4_LITE_M #(
	  .WIDTH (32),
	  .ADDR_W(32)
  ) u0_lsu_axi4_manager (
    // General read related inputs and outpus
    .ACLK     (clk),
    .ARESETn  (!rst),
    .M_IRREQ  (rreq),
    .M_IARADDR(araddr),
    .M_IARPROT(arprot),
    .M_ORDATA (ordata),
    .M_ORERROR(rerror),
    // General write related inputs and outpus
    .M_IAWREQ (awreq),
    .M_IWREQ  (wreq),
    .M_IAWADDR(awaddr),
    .M_IWDATA (wdata_aligned),
    .M_IWSTRB (wstrb),
    .M_IAWPROT(awprot),
    .M_OWERROR(werror),
    // AR channel
    .M_ARREADY(axi_m_lsu.arready),
    .M_ARVALID(axi_m_lsu.arvalid),
    .M_ARADDR (axi_m_lsu.araddr),
    .M_ARPROT (axi_m_lsu.arprot),
    // R channel
    .M_RDATA  (axi_m_lsu.rdata),
    .M_RRESP  (axi_m_lsu.rresp),
    .M_RVALID (axi_m_lsu.rvalid),
    .M_RREADY (axi_m_lsu.rready),
    // AW channel
    .M_AWREADY(axi_m_lsu.awready),
    .M_AWVALID(axi_m_lsu.awvalid),
    .M_AWADDR (axi_m_lsu.awaddr),
    .M_AWPROT (axi_m_lsu.awprot),
    // W channel
    .M_WREADY (axi_m_lsu.wready),
    .M_WVALID (axi_m_lsu.wvalid),
    .M_WDATA  (axi_m_lsu.wdata),
    .M_WSTRB  (axi_m_lsu.wstrb),
    // B channel
    .M_BRESP  (axi_m_lsu.bresp),
    .M_BVALID (axi_m_lsu.bvalid),
    .M_BREADY (axi_m_lsu.bready)
  );

//--------------------------------------------------
// 1) valid_mem_data: mem data is valid when read transaction is done
// 2) load_done: axi write transaction is done
//--------------------------------------------------
  assign valid_mem_data = axi_m_lsu.rready && axi_m_lsu.rvalid;
  assign load_done      = axi_m_lsu.bvalid && axi_m_lsu.bready;

endmodule
