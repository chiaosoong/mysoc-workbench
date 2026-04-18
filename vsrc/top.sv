/**********************************
* RV32E-NPC TOP
**********************************/
module top
import soc_params::*;
(
  input               clk, rst,
  output logic [15:0] led_o
);
  logic [31:0] instr;
  logic [3:0]  mem_op;
  logic [31:0] mem_data;
  logic [31:0] imm;
  logic [31:0] alu_result, R_rs1, R_rs2;
  logic [31:0] R_csr, R_wr_csr;
  logic [4:0]  rs1, rs2, rd;
  logic [2:0]  csr_idx;
  logic        wr_csr_sel;
  logic        gpr_en, csr_en;
  logic [1:0]  wr_gpr_sel;
  logic [4:0]  alu_sel;
  logic        op_A_sel, op_B_sel;
  logic        load_done;           // load (axi write) is done
  // mem_op parameters
  localparam LW  = 4'b1000;
  localparam LH  = 4'b1001;
  localparam LHU = 4'b1010;
  localparam LBU = 4'b1011;
  localparam LB  = 4'b1100;
  localparam SW  = 4'b1101;
  localparam SH  = 4'b1110;
  localparam SB  = 4'b1111;

//--------------------------------------------------
// Progran Counter:
// 1. Increment by 4, unless
// 2. Jump or branch: indicated by is_flow_ctrl, or
// 3. Ecall or mret: indicated by is_ecall or is_mret
//--------------------------------------------------
  logic        is_flow_ctrl;       // Control flow instructions: jump and branch
  logic        is_ecall;           // ECALL: pc jumps to mtvec
  logic        is_mret;            // MRET: pc jumps to mepc
  logic        valid_instr;
  logic [31:0] current_pc, next_pc;
  logic        pc_update_stall;
  logic        valid_mem_data;
  // Stall pc update when LOAD and Store not done
  assign pc_update_stall = ((mem_op == LB || mem_op == LBU || mem_op == LH || mem_op == LHU || mem_op == LW) && !valid_mem_data) ||
    ((mem_op == SB || mem_op == SH || mem_op == SW) && !load_done);
  always_comb begin
    if (valid_instr && !pc_update_stall) begin
      if (is_flow_ctrl)
        next_pc = alu_result;
      else if (is_ecall || is_mret)
        next_pc = R_csr;
      else
        next_pc = current_pc + 32'h4;
    end
    else
      next_pc = current_pc;
  end

  always_ff @(posedge clk) begin
    if (rst)
      current_pc <= BROM_BASE;
    else
      current_pc <= next_pc;
  end


//--------------------------------------------------
// Interfaces: AXI4-Lite for RAM and peripherals
//--------------------------------------------------
  axi4_if #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32)
  ) ifu_axi();

  axi4_if #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32)
  ) lsu_axi();

  axi4_if #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32)
  ) rom_axi();

  axi4_if #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32)
  ) ram_axi();

  axi4_if #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32)
  ) uart_axi();

  axi4_if #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32)
  ) led_axi();


//--------------------------------------------------
// Instruction Fetch Unit
//--------------------------------------------------
  logic        ifu_rerror;

  IFU u0_ifu(
    .axi_m_ifu        (ifu_axi),
    .error            (ifu_rerror),
    .pc               (current_pc),
    .next_pc          (next_pc),
    .load_done        (load_done),
    .rst              (rst),
    .clk              (clk),
    .mem_op           (mem_op),
    .valid_instr      (valid_instr),
    .instr            (instr)
  );

//--------------------------------------------------
// Instruction Decode Unit
//--------------------------------------------------
  IDU u1_idu(
    .instr        (instr),
    .valid_instr  (valid_instr),
    .mem_op       (mem_op),
    .gpr_en       (gpr_en),
    .csr_en       (csr_en),
    .wr_gpr_sel   (wr_gpr_sel),
    .wr_csr_sel   (wr_csr_sel),
    .alu_sel      (alu_sel),
    .op_A_sel     (op_A_sel),
    .op_B_sel     (op_B_sel),
    .is_flow_ctrl (is_flow_ctrl),
    .is_ecall     (is_ecall),
    .is_mret      (is_mret),
    .imm          (imm),
    .rs1          (rs1),
    .rs2          (rs2),
    .rd           (rd),
    .csr_idx      (csr_idx)
  );

//--------------------------------------------------
// EXecution Unit
//--------------------------------------------------
  EXU u2_exu(
    .alu_sel  (alu_sel),
    .op_A_sel (op_A_sel),
    .op_B_sel (op_B_sel),
    .pc       (current_pc),
    .snpc     (current_pc + 32'h4),
    .imm      (imm),
    .R_rs1    (R_rs1),
    .R_rs2    (R_rs2),
    .R_csr    (R_csr),
    .result   (alu_result)
  );

//--------------------------------------------------
// Write Back Unit
//--------------------------------------------------
  logic [31:0] check_code; // Check a0 value
  WBU u3_wbu(
    .wr_gpr_sel    (wr_gpr_sel),
    .rd            (rd),
    .clk           (clk),
    .rst           (rst),
    .gpr_en        (gpr_en && valid_instr),
    .valid_mem_data(valid_mem_data),
    .rs1           (rs1),
    .rs2           (rs2),
    .pc            (current_pc),
    .R_rs1         (R_rs1),
    .R_rs2         (R_rs2),
    .check_code    (check_code),
    .alu_result    (alu_result),
    .mem_data      (mem_data)
  );

//--------------------------------------------------
// Load and Store Unit
//--------------------------------------------------
  logic        lsu_rerror;
  logic        lsu_werror;
  LSU u4_lsu(
    .axi_m_lsu        (lsu_axi),
    .rerror           (lsu_rerror),
    .werror           (lsu_werror),
    .clk              (clk),
    .rst              (rst),
    .mem_op           (mem_op),
    .valid_instr      (valid_instr),
    .addr             (alu_result),
    .wdata            (R_rs2),
    .valid_mem_data   (valid_mem_data),
    .load_done        (load_done),
    .rdata            (mem_data)
  );

//--------------------------------------------------
// Control and State Registers
//--------------------------------------------------
  assign R_wr_csr = wr_csr_sel ? (R_rs1 | R_csr) : R_rs1;
  CSR u5_csr(
    .clk      (clk),
    .rst      (rst),
    .wen      (csr_en && valid_instr),
    .pc       (current_pc),
    .is_ecall (is_ecall && valid_instr),
    .wdata    (R_wr_csr),
    .waddr    (csr_idx),
    .raddr    (is_ecall ? 3'b100 : (is_mret ? 3'b101 : csr_idx)),
    .rdata    (R_csr)
  );

//--------------------------------------------------
// AXI4-Lite Interface Arbiter and Xbar
//--------------------------------------------------
  XBAR_ARBITER_WRAPPER u6_xbar (
    .ACLK      (clk),
    .ARESETn   (!rst),
    .axi_m_lsu (lsu_axi),
    .axi_m_ifu (ifu_axi),
    .axi_s_ram (ram_axi),
    .axi_s_rom (rom_axi),
    .axi_s_led (led_axi),
    .axi_s_uart(uart_axi)
  );

//--------------------------------------------------
// DP RAM as AXI4-Lite Subordinate
//--------------------------------------------------
  DP_RAM_AXI4_S u7_ram(
    .ACLK     (clk),
    .ARESETn  (!rst),
    .axi_s    (ram_axi)
  );

//--------------------------------------------------
// UART with AXI4 Interface
//--------------------------------------------------
  UART_AXI4_S u8_uart(
    .ACLK     (clk),
    .ARESETn  (!rst),
    .axi_s    (uart_axi)
  );

//--------------------------------------------------
// LED with AXI4 Interface
//--------------------------------------------------
  LED_AXI4_S u9_led(
    .ACLK     (clk),
    .ARESETn  (!rst),
    .LED_O    (led_o),
    .axi_s    (led_axi)
  );

//--------------------------------------------------
// Boot ROM with AXI4 Interface
//--------------------------------------------------
  BOOT_ROM_AXI4_S u10_brom(
    .ACLK     (clk),
    .ARESETn  (!rst),
    .axi_s    (rom_axi)
  );

//--------------------------------------------------
// EBREAK Implementation
//--------------------------------------------------
  always_ff @(posedge clk) begin
    if (instr == EBREAK && valid_instr) begin
// synthesis translate_off
      $display("[NPC] npc: PC at EBREAK is 0x%08x. Check code is %d", current_pc, check_code);
// synthesis translate_on
    end
  end

endmodule
