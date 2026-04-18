/**********************************
* AXI4-Lite Interface Arbiter for LSU and IFU
**********************************/
module XBAR_ARBITER_WRAPPER
import soc_params::*;
(
  // *** Global clock and reset ***
  input                           ACLK, ARESETn,
  axi4_if.subordinate_lite        axi_m_lsu,
  axi4_if.read_subordinate_lite   axi_m_ifu,
  axi4_if.manager_lite            axi_s_ram,
  axi4_if.read_manager_lite       axi_s_rom,
  axi4_if.write_manager_lite      axi_s_uart,
  axi4_if.write_manager_lite      axi_s_led
);

//--------------------------------------------------
// Write channel bypass:
// Only LSU performs write operation
//--------------------------------------------------
  always_comb begin
    axi_s_ram.awaddr   = axi_m_lsu.awaddr;
    axi_s_uart.awaddr  = axi_m_lsu.awaddr;
    axi_s_led.awaddr   = axi_m_lsu.awaddr;
    axi_s_ram.awprot   = axi_m_lsu.awprot;
    axi_s_uart.awprot  = axi_m_lsu.awprot;
    axi_s_led.awprot   = axi_m_lsu.awprot;
    axi_m_lsu.awready  = 1'b0;
    axi_s_ram.awvalid  = 1'b0;
    axi_s_uart.awvalid = 1'b0;
    axi_s_led.awvalid  = 1'b0;
    if (axi_m_lsu.awvalid) begin
      if (axi_m_lsu.awaddr == UART_ADDR) begin
        axi_s_uart.awvalid = 1'b1;
        axi_m_lsu.awready  = axi_s_uart.awready;
      end else if (axi_m_lsu.awaddr == LED_OUT) begin
        axi_s_led.awvalid = 1'b1;
        axi_m_lsu.awready  = axi_s_led.awready;
      end else begin
        axi_s_ram.awvalid = 1'b1;
        axi_m_lsu.awready = axi_s_ram.awready;
      end
    end
  end

  always_comb begin
    axi_s_ram.wdata   = axi_m_lsu.wdata;
    axi_s_uart.wdata  = axi_m_lsu.wdata;
    axi_s_led.wdata   = axi_m_lsu.wdata;
    axi_s_ram.wstrb   = axi_m_lsu.wstrb;
    axi_s_uart.wstrb  = axi_m_lsu.wstrb;
    axi_s_led.wstrb   = axi_m_lsu.wstrb;
    axi_m_lsu.wready  = 1'b0;
    axi_s_ram.wvalid  = 1'b0;
    axi_s_uart.wvalid = 1'b0;
    axi_s_led.wvalid  = 1'b0;
    if (axi_m_lsu.wvalid) begin
      if (axi_m_lsu.awaddr == UART_ADDR) begin
        axi_s_uart.wvalid = 1'b1;
        axi_m_lsu.wready  = axi_s_uart.wready;
      end else if (axi_m_lsu.awaddr == LED_OUT) begin
        axi_s_led.wvalid = 1'b1;
        axi_m_lsu.wready = axi_s_led.wready;
      end else begin
        axi_s_ram.wvalid = 1'b1;
        axi_m_lsu.wready = axi_s_ram.wready;
      end
    end
  end

  always_comb begin
    axi_m_lsu.bresp   = 2'b00;
    axi_m_lsu.bvalid  = 1'b0;
    axi_s_ram.bready  = 1'b0;
    axi_s_uart.bready = 1'b0;
    axi_s_led.bready  = 1'b0;
    if (axi_s_ram.bvalid) begin
      axi_m_lsu.bresp  = axi_s_ram.bresp;
      axi_m_lsu.bvalid = axi_s_ram.bvalid;
      axi_s_ram.bready = axi_m_lsu.bready;
    end else if (axi_s_uart.bvalid) begin
      axi_m_lsu.bresp   = axi_s_uart.bresp;
      axi_m_lsu.bvalid  = axi_s_uart.bvalid;
      axi_s_uart.bready = axi_m_lsu.bready;
    end else if (axi_s_led.bvalid) begin
      axi_m_lsu.bresp   = axi_s_led.bresp;
      axi_m_lsu.bvalid  = axi_s_led.bvalid;
      axi_s_led.bready  = axi_m_lsu.bready;
    end
  end

//--------------------------------------------------
// IFU and LSU read request/grant array:
// [0] -> LSU, [1] -> IFU
//--------------------------------------------------
  logic [1:0] req, reg_req;
  logic [1:0] grt;

//--------------------------------------------------
// Arbiter state parameter
//--------------------------------------------------
  typedef enum logic [1:0] {IDLE, ROM_BUSY, RAM_BUSY} r_state_type;
  r_state_type r_current_state, r_next_state;

//--------------------------------------------------
// Arbiter state FSM
//--------------------------------------------------
  always_ff @(posedge ACLK) begin
    if (!ARESETn) begin
      r_current_state <= IDLE;
      reg_req         <= 2'b00;
    end else begin
      r_current_state <= r_next_state;
      reg_req         <= req;
    end
  end
  logic arbiter_en;
  always_comb begin
    r_next_state = r_current_state;
    req          = reg_req;
    arbiter_en   = 1'b0;
    case(r_current_state)
      IDLE: begin
        req[0] = axi_m_lsu.arvalid;
        req[1] = axi_m_ifu.arvalid;
        if (axi_m_lsu.arvalid) begin
          if (axi_m_lsu.araddr < BROM_BASE + BROM_DEPTH)
            r_next_state = ROM_BUSY;
          else if ((axi_m_lsu.araddr >= MRAM_BASE) && (axi_m_lsu.araddr < MRAM_BASE + MRAM_DEPTH))
            r_next_state = RAM_BUSY;
        end else if (axi_m_ifu.arvalid) begin
          if (axi_m_ifu.araddr < BROM_BASE + BROM_DEPTH)
            r_next_state = ROM_BUSY;
          else if ((axi_m_ifu.araddr >= MRAM_BASE) && (axi_m_ifu.araddr < MRAM_BASE + MRAM_DEPTH))
            r_next_state = RAM_BUSY;
        end
      end
      RAM_BUSY: begin
        if (axi_s_ram.rvalid && axi_s_ram.rready) begin // after read transaction, update priority
          r_next_state = IDLE;
          arbiter_en   = 1'b1;
        end
      end
      ROM_BUSY: begin
        if (axi_s_rom.rvalid && axi_s_rom.rready) begin // after read transaction, update priority
          r_next_state = IDLE;
          arbiter_en   = 1'b1;
        end
      end
      default:;
    endcase
  end


  RR_ARBITER #(.NR(2)) u_rr_arbiter(
	  .CLK(ACLK),
	  .RSTn(ARESETn),
	  .REQ(req),
	  .EN(arbiter_en),
	  .GRT(grt)
  );


//--------------------------------------------------
// R and AR channel signals MUX
//--------------------------------------------------
  always_comb begin
    axi_s_ram.araddr  = 32'h8000_0000;
    axi_s_ram.arvalid = 1'b0;
    axi_s_ram.arprot  = 3'b100;
    axi_s_rom.araddr  = 32'h0000_0000;
    axi_s_rom.arvalid = 1'b0;
    axi_s_rom.arprot  = 3'b100;
    axi_m_lsu.arready = 1'b0;
    axi_m_ifu.arready = 1'b0;

    axi_s_ram.rready  = 1'b0;
    axi_s_rom.rready  = 1'b0;
    axi_m_lsu.rdata   = 0;
    axi_m_lsu.rresp   = 0;
    axi_m_lsu.rvalid  = 0;
    axi_m_ifu.rdata   = 0;
    axi_m_ifu.rresp   = 0;
    axi_m_ifu.rvalid  = 0;
    case (grt)
      2'b01: begin // LSU owns the mem read channels
        if (axi_m_lsu.araddr < BROM_BASE + BROM_DEPTH) begin
          axi_s_rom.araddr  = axi_m_lsu.araddr;
          axi_s_rom.arvalid = axi_m_lsu.arvalid;
          axi_s_rom.arprot  = axi_m_lsu.arprot;
          axi_m_lsu.arready = axi_s_rom.arready;

          axi_m_lsu.rdata   = axi_s_rom.rdata;
          axi_m_lsu.rresp   = axi_s_rom.rresp;
          axi_m_lsu.rvalid  = axi_s_rom.rvalid;
          axi_s_rom.rready  = axi_m_lsu.rready;
        end else if ((axi_m_lsu.araddr >= MRAM_BASE) && (axi_m_lsu.araddr < MRAM_BASE + MRAM_DEPTH)) begin
          axi_s_ram.araddr  = axi_m_lsu.araddr;
          axi_s_ram.arvalid = axi_m_lsu.arvalid;
          axi_s_ram.arprot  = axi_m_lsu.arprot;
          axi_m_lsu.arready = axi_s_ram.arready;

          axi_m_lsu.rdata   = axi_s_ram.rdata;
          axi_m_lsu.rresp   = axi_s_ram.rresp;
          axi_m_lsu.rvalid  = axi_s_ram.rvalid;
          axi_s_ram.rready  = axi_m_lsu.rready;
        end
      end
      2'b10: begin // IFU owns the mem read channels
        if (axi_m_ifu.araddr < BROM_BASE + BROM_DEPTH) begin
          axi_s_rom.araddr  = axi_m_ifu.araddr;
          axi_s_rom.arvalid = axi_m_ifu.arvalid;
          axi_s_rom.arprot  = axi_m_ifu.arprot;
          axi_m_ifu.arready = axi_s_rom.arready;

          axi_m_ifu.rdata   = axi_s_rom.rdata;
          axi_m_ifu.rresp   = axi_s_rom.rresp;
          axi_m_ifu.rvalid  = axi_s_rom.rvalid;
          axi_s_rom.rready  = axi_m_ifu.rready;
        end else if ((axi_m_ifu.araddr >= MRAM_BASE) && (axi_m_ifu.araddr < MRAM_BASE + MRAM_DEPTH)) begin
          axi_s_ram.araddr  = axi_m_ifu.araddr;
          axi_s_ram.arvalid = axi_m_ifu.arvalid;
          axi_s_ram.arprot  = axi_m_ifu.arprot;
          axi_m_ifu.arready = axi_s_ram.arready;

          axi_m_ifu.rdata   = axi_s_ram.rdata;
          axi_m_ifu.rresp   = axi_s_ram.rresp;
          axi_m_ifu.rvalid  = axi_s_ram.rvalid;
          axi_s_ram.rready  = axi_m_ifu.rready;
        end
      end
      default: ;
    endcase
  end

endmodule
