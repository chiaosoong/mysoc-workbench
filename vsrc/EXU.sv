/**********************************
* EXecution Unit
**********************************/
module EXU (
  input [31:0] imm,
  input [31:0] R_rs1, R_rs2, R_csr,
  input [31:0] pc, snpc,
  input [4:0]  alu_sel,
  input        op_A_sel, op_B_sel,

  output logic [31:0] result
);

//--------------------------------------------------
//  Operand A and B
//--------------------------------------------------
  logic [31:0] op_A, op_B;
  assign op_A = op_A_sel ? pc  : R_rs1;
  assign op_B = op_B_sel ? imm : R_rs2;

//--------------------------------------------------
//  ALU results
//--------------------------------------------------
  logic [31:0] result_add, result_jalr, result_sub;
  logic [31:0] result_xor, result_or, result_and;
  logic [31:0] result_sll, result_sra, result_srl;
  logic [31:0] result_slt, result_sltu;
  logic [31:0] result_beq, result_bne, result_bgeu;
  logic [31:0] result_bge, result_blt, result_bltu;
  assign result_add  = op_A + op_B;                 // ADDI, ADD, AUIPC, LW, LH, LHU, LBU, LB, SW, SH, SB, JAL
  assign result_jalr = result_add & 32'hffff_fffe;  // JALR
  assign result_sub  = op_A - op_B;                 // SUB
  assign result_xor  = op_A ^ op_B;                 // XOR, XORI
  assign result_or   = op_A | op_B;                 // OR, ORI
  assign result_and  = op_A & op_B;                 // AND, ANDI
  assign result_sll  = op_A << op_B[4:0];           // SLL, SLLI
  assign result_sra  = $signed(op_A) >>> op_B[4:0]; // SRA, SRAI
  assign result_srl  = op_A >> op_B[4:0];           // SRL, SRLI
  assign result_sltu = ($unsigned(op_A) < $unsigned(op_B)) ? 32'b1 : 32'b0; // SLTU, SLTIU
  assign result_slt  = ($signed(op_A) < $signed(op_B)) ? 32'b1 : 32'b0;     // SLT, SLTI
  assign result_beq  = (op_A == op_B) ? imm + pc : pc + 4;                      // BEQ
  assign result_bne  = (op_A != op_B) ? imm + pc : pc + 4;                      // BNE
  assign result_bge  = ($signed(op_A) >= $signed(op_B)) ? imm + pc : snpc;      // BGE
  assign result_blt  = ($signed(op_A) < $signed(op_B)) ? imm + pc : snpc;       // BLT
  assign result_bltu = ($unsigned(op_A) < $unsigned(op_B)) ? imm + pc : snpc;   // BLTU
  assign result_bgeu = ($unsigned(op_A) >= $unsigned(op_B)) ? imm + pc : snpc;  // BGEU

//--------------------------------------------------
//  ALU result selection
//--------------------------------------------------
  localparam ADD  = 5'b00000; // ADDI, ADD, AUIPC, LW, LH, LHU, LBU, LB, SW, SH, SB, JAL
  localparam JALR = 5'b00001; // JALR
  localparam SUB  = 5'b00010; // SUB
  localparam XOR  = 5'b00011; // XOR, XORI
  localparam OR   = 5'b00100; // OR, ORI
  localparam AND  = 5'b00101; // AND, ANDI
  localparam SLL  = 5'b00110; // SLL, SLLI
  localparam SRA  = 5'b00111; // SRA, SRAI
  localparam SRL  = 5'b01000; // SRL, SRLI
  localparam SLTU = 5'b01001; // SLTU, SLTIU
  localparam SLT  = 5'b01010; // SLT, SLTI
  localparam LUI  = 5'b01011; // LUI
  localparam BEQ  = 5'b01100; // BEQ
  localparam BNE  = 5'b01101; // BNE
  localparam BGE  = 5'b01110; // BGE
  localparam BGEU = 5'b01111; // BGEU
  localparam BLT  = 5'b10000; // BLT
  localparam BLTU = 5'b10001; // BLTU
  localparam CSR  = 5'b10010; // CSR

  always_comb begin
    case (alu_sel)
      ADD:   result = result_add;
      JALR:  result = result_jalr;
      SUB:   result = result_sub;
      XOR:   result = result_xor;
      OR:    result = result_or;
      AND:   result = result_and;
      SLL:   result = result_sll;
      SRA:   result = result_sra;
      SRL:   result = result_srl;
      SLTU:  result = result_sltu;
      SLT:   result = result_slt;
      LUI:   result = imm;
      BEQ:   result = result_beq;
      BNE:   result = result_bne;
      BGE:   result = result_bge;
      BLT:   result = result_blt;
      BLTU:  result = result_bltu;
      BGEU:  result = result_bgeu;
      CSR:   result = R_csr;
      default: result = 0;
    endcase
  end
endmodule
