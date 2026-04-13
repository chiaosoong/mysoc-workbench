/**********************************
* AXI4 Full SystemVerilog Interface
* Supports parameterised address width, data width, and ID width
**********************************/
interface axi4_if #(
  parameter int ADDR_WIDTH = 32,
  parameter int DATA_WIDTH = 32,
  parameter int ID_WIDTH   = 4,
  parameter int USER_WIDTH = 1
) ();

  localparam int STRB_WIDTH = DATA_WIDTH / 8;
/* verilator lint_off UNUSEDSIGNAL */
  logic [ID_WIDTH-1:0]    awid;
  logic [7:0]             awlen;
  logic [2:0]             awsize;
  logic [1:0]             awburst;
  logic                   awlock;
  logic [3:0]             awcache;
  logic [3:0]             awqos;
  logic [3:0]             awregion;
  logic [USER_WIDTH-1:0]  awuser;
/* verilator lint_on UNUSEDSIGNAL */
  logic [ADDR_WIDTH-1:0]  awaddr;
  logic [2:0]             awprot;
  logic                   awvalid;
  logic                   awready;

/* verilator lint_off UNUSEDSIGNAL */
  logic                   wlast;
  logic [USER_WIDTH-1:0]  wuser;
/* verilator lint_on UNUSEDSIGNAL */
  logic [STRB_WIDTH-1:0]  wstrb;
  logic [DATA_WIDTH-1:0]  wdata;
  logic                   wvalid;
  logic                   wready;

/* verilator lint_off UNUSEDSIGNAL */
  logic [ID_WIDTH-1:0]    bid;
  logic [USER_WIDTH-1:0]  buser;
/* verilator lint_on UNUSEDSIGNAL */
  logic [1:0]             bresp;
  logic                   bvalid;
  logic                   bready;

/* verilator lint_off UNUSEDSIGNAL */
  logic [ID_WIDTH-1:0]    arid;
  logic [7:0]             arlen;
  logic [2:0]             arsize;
  logic [1:0]             arburst;
  logic                   arlock;
  logic [3:0]             arcache;
  logic [3:0]             arqos;
  logic [3:0]             arregion;
  logic [USER_WIDTH-1:0]  aruser;
/* verilator lint_on UNUSEDSIGNAL */
  logic [ADDR_WIDTH-1:0]  araddr;
  logic [2:0]             arprot;
  logic                   arvalid;
  logic                   arready;

/* verilator lint_off UNUSEDSIGNAL */
  logic [ID_WIDTH-1:0]    rid;
  logic                   rlast;
  logic [USER_WIDTH-1:0]  ruser;
/* verilator lint_on UNUSEDSIGNAL */
  logic [DATA_WIDTH-1:0]  rdata;
  logic [1:0]             rresp;
  logic                   rvalid;
  logic                   rready;

  modport read_manager_lite (
    output araddr, arprot, arvalid,
    input  arready,
    input  rdata, rresp, rvalid,
    output rready
  );

  modport read_subordinate_lite (
    input  araddr, arprot, arvalid,
    output arready,
    output rdata, rresp, rvalid,
    input  rready
  );

  modport manager_lite (
    output awaddr, awprot, awvalid,
    input  awready,
    output wdata, wstrb, wvalid,
    input  wready,
    input  bresp, bvalid,
    output bready,
    output araddr, arprot, arvalid,
    input  arready,
    input  rdata, rresp, rvalid,
    output rready
  );

  modport write_subordinate_lite (
    input  awaddr, awprot, awvalid,
    output awready,
    input  wdata, wstrb, wvalid,
    output wready,
    output bresp, bvalid,
    input  bready
  );

  modport write_manager_lite (
    output awaddr, awprot, awvalid,
    input  awready,
    output wdata, wstrb, wvalid,
    input  wready,
    input  bresp, bvalid,
    output bready
  );

  modport subordinate_lite (
    input  awaddr, awprot, awvalid,
    output awready,
    input  wdata, wstrb, wvalid,
    output wready,
    output bresp, bvalid,
    input  bready,
    input  araddr, arprot, arvalid,
    output arready,
    output rdata, rresp, rvalid,
    input  rready
  );

  modport manager (
    output awid, awaddr, awlen, awsize, awburst, awlock,
        awcache, awprot, awqos, awregion, awuser, awvalid,
    input  awready,
    output wdata, wstrb, wlast, wuser, wvalid,
    input  wready,
    input  bid, bresp, buser, bvalid,
    output bready,
    output arid, araddr, arlen, arsize, arburst, arlock,
        arcache, arprot, arqos, arregion, aruser, arvalid,
    input  arready,
    input  rid, rdata, rresp, rlast, ruser, rvalid,
    output rready
  );

  modport subordinate (
    input  awid, awaddr, awlen, awsize, awburst, awlock,
        awcache, awprot, awqos, awregion, awuser, awvalid,
    output awready,
    input  wdata, wstrb, wlast, wuser, wvalid,
    output wready,
    output bid, bresp, buser, bvalid,
    input  bready,
    input  arid, araddr, arlen, arsize, arburst, arlock,
        arcache, arprot, arqos, arregion, aruser, arvalid,
    output arready,
    output rid, rdata, rresp, rlast, ruser, rvalid,
    input  rready
  );

endinterface : axi4_if
