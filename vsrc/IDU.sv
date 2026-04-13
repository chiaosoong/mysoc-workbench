/**********************************
* Instruction Decode Unit:
* a) Decode the instuction
* b) Generate ctrl signals and imm
**********************************/
module IDU (
  input [31:0] instr,
  input        valid_instr,

  output logic [4:0]  rs1, rs2, rd,      // Source and Dest Regs Index
  output logic [2:0]  csr_idx,           // CSR Regs Index
  output logic        gpr_en,            // GPR Write Enable
  output logic        csr_en,            // CSR Write Enable
  //output logic        mem_en,            // Memory Write Enable
  output logic [3:0]  mem_op,            // Memory oepration ID
  output logic [31:0] imm,               // Imm
  output logic        is_flow_ctrl,      // Flow Control Flag (branch or Jump)
  output logic        is_ecall,          // ECALL Flag
  output logic        is_mret,           // MRET Flag
  output logic        wr_csr_sel,        // 0: CSRRW, 1: CSRRS
  output logic [1:0]  wr_gpr_sel,        // 00: ALU, 01: load(mem), 10: jump
  output logic [4:0]  alu_sel,           // ALU Result Selection
  output logic        op_A_sel, op_B_sel // ALU Operand Selection
);

//--------------------------------------------------
//  Immeidate: I-type, U-type, S-type, J-type, B-type
//--------------------------------------------------
  logic [31:0] imm_i, imm_u, imm_s, imm_j, imm_b;
  assign imm_i = {{20{instr[31]}}, instr[31:20]};
  assign imm_u = {instr[31:12], {12{1'b0}}};
  assign imm_s = {{20{instr[31]}}, instr[31:25], instr[11:7]};
  assign imm_j = {{12{instr[31]}}, instr[19:12],
                   instr[20], instr[30:21], {1'b0}};
  assign imm_b = {{20{instr[31]}}, instr[7], instr[30:25],
                   instr[11:8], {1'b0}};
//--------------------------------------------------
//  OP Code, Funct3 & Funct7
//--------------------------------------------------
  logic [6:0] op_code;
  logic [2:0] funct3;
  logic [6:0] funct7;
  assign op_code = instr[6:0];
  assign funct3  = instr[14:12];
  assign funct7  = instr[31:25];
//--------------------------------------------------
//  Decode instcution and Obtain Control Signals
//--------------------------------------------------
  assign rs1 = instr[19:15];
  assign rs2 = instr[24:20];
  assign rd  = instr[11:7];
  always_comb begin
    case(instr[31:20])
      12'hb00: csr_idx = 3'b000;  // mcycle
      12'hb80: csr_idx = 3'b001;  // mcycleh
      12'hf11: csr_idx = 3'b010;  // mvendorid
      12'hf12: csr_idx = 3'b011;  // marchid
      12'h305: csr_idx = 3'b100;  // mtvec
      12'h341: csr_idx = 3'b101;  // mepc
      12'h300: csr_idx = 3'b110;  // mstatus
      12'h342: csr_idx = 3'b111;  // mcause
      default: csr_idx = 3'b000;
    endcase
  end

  always_comb begin
    gpr_en       = 1'b1;
    csr_en       = 1'b0;
    //mem_en       = 1'b0;
    mem_op       = 4'b0;
    wr_csr_sel   = 1'b0;
    wr_gpr_sel   = 2'b00;
    is_ecall     = 1'b0;
    is_mret      = 1'b0;
    is_flow_ctrl = 1'b0;
    imm          = 32'b0;
    alu_sel      = 5'd0;
    op_A_sel     = 1'b0;
    op_B_sel     = 1'b0;
    case (op_code)
      7'b0010011: begin // I-type
        imm      = imm_i;
        op_A_sel = 1'b0;
        op_B_sel = 1'b1;
        case (funct3)
          3'b000: alu_sel = 5'b00000;  // ADDI
          3'b001: alu_sel = 5'b00110;  // SLLI
          3'b010: alu_sel = 5'b01010;  // SLTI
          3'b011: alu_sel = 5'b01001;  // SLTIU
          3'b111: alu_sel = 5'b00101;  // ANDI
          3'b100: alu_sel = 5'b00011;  // XORI
          3'b110: alu_sel = 5'b00100;  // ORI
          3'b101: begin
            if (funct7 == 7'b0100000) alu_sel = 5'b00111; // SRAI
            if (funct7 == 7'b0000000) alu_sel = 5'b01000; // SRLI
          end
          default: begin
            `ifndef SYNTHESIS
              $display("Invalid instruction funct3: I-Type");
            `endif
          end
        endcase
      end
      7'b1100111: begin
        case (funct3)
          3'b000: begin     // JALR
            imm          = imm_i;
            op_A_sel     = 1'b0;
            op_B_sel     = 1'b1;
            alu_sel      = 5'b00001;
            is_flow_ctrl = 1'b1;
            wr_gpr_sel   = 2'b10;
          end
          default: begin
            `ifndef SYNTHESIS
              $display("Invalid instruction funct3: I-type");
            `endif
          end
        endcase
      end
      7'b0110011: begin // R-type: two regs, no imm
        op_A_sel = 1'b0;
        op_B_sel = 1'b0;
        case(funct3)
          3'b000: begin
            if (funct7 == 7'b0000000) alu_sel = 5'b00000; // ADD
            else if (funct7 == 7'b0100000) alu_sel = 5'b00010; // SUB
            else begin
              `ifndef SYNTHESIS
                $display("Invalid instruction funct7: R-type, funct3 = %b", funct3);
              `endif
            end
          end
          3'b011: begin
            if (funct7 == 7'b0) alu_sel = 5'b01001; // SLTU
            else begin
              `ifndef SYNTHESIS
                $display("Invalid instruction funct7: R-type, funct3 = %b", funct3);
              `endif
            end
          end
          3'b010: begin
            if (funct7 == 7'b0) alu_sel = 5'b01010; //  SLT
            else begin
              `ifndef SYNTHESIS
                $display("Invalid instruction funct7: R-type, funct3 = %b", funct3);
              `endif
            end
          end
          3'b100: begin
            if (funct7 == 7'b0) alu_sel = 5'b00011;  // XOR
            else begin
              `ifndef SYNTHESIS
                $display("Invalid instruction funct7: R-type, funct3 = %b", funct3);
              `endif
            end
          end
          3'b110: begin
            if (funct7 == 7'b0) alu_sel = 5'b00100;  // OR
            else begin
              `ifndef SYNTHESIS
                $display("Invalid instruction funct7: R-type, funct3 = %b", funct3);
              `endif
            end
          end
          3'b111: begin
            if (funct7 == 7'b0) alu_sel = 5'b00101;  // AND
            else begin
              `ifndef SYNTHESIS
                $display("Invalid instruction funct7: R-type, funct3 = %b", funct3);
              `endif
            end
          end
          3'b001: begin
            if (funct7 == 7'b0) alu_sel = 5'b00110;  // SLL
            else begin
              `ifndef SYNTHESIS
                $display("Invalid instruction funct7: R-type, funct3 = %b", funct3);
              `endif
            end
          end
          3'b101: begin
            if (funct7 == 7'b0100000) alu_sel = 5'b00111;  // SRA
            else if (funct7 == 7'b0000000) alu_sel = 5'b01000;  // SRL
            else begin
              `ifndef SYNTHESIS
                $display("Invalid instruction funct7: R-type, funct3 = %b", funct3);
              `endif
            end
          end
          default: begin
              `ifndef SYNTHESIS
                $display("Invalid instruction funct3: R-type");
              `endif
          end
        endcase
      end
      7'b0110111: begin // LUI
        imm      = imm_u;
        op_A_sel = 1'b0;
        op_B_sel = 1'b1;
        alu_sel  = 5'b01011;
      end
      7'b0010111: begin // AUIPC
        imm      = imm_u;
        op_A_sel = 1'b1;
        op_B_sel = 1'b1;
        alu_sel  = 5'b0;
      end
      7'b0100011: begin // S-type
        gpr_en   = 1'b0;
        //mem_en   = 1'b1;
        imm      = imm_s;
        op_A_sel = 1'b0;
        op_B_sel = 1'b1;
        wr_gpr_sel = 2'b11;
        if (funct3 == 3'b010) begin       // SW
          alu_sel = 5'b0;
          mem_op  = 4'b1101;
        end
        else if (funct3 == 3'b001) begin  // SH
          alu_sel = 5'b0;
          mem_op  = 4'b1110;
        end
        else if (funct3 == 3'b000) begin  // SB
          alu_sel = 5'b0;
          mem_op  = 4'b1111;
        end
        else begin
          `ifndef SYNTHESIS
            $display("Invalid instruction funct3: S-type");
          `endif
        end
      end
      7'b0000011: begin
        imm      = imm_i;
        op_A_sel = 1'b0;
        op_B_sel = 1'b1;
        wr_gpr_sel = 2'b01;
        if (funct3 == 3'b010) begin       // LW
          alu_sel = 5'b0;
          mem_op = 4'b1000;
        end
        else if (funct3 == 3'b001) begin  // LH
          alu_sel = 5'b0;
          mem_op = 4'b1001;
        end
        else if (funct3 == 3'b101) begin  // LHU
          alu_sel = 5'b0;
          mem_op = 4'b1010;
        end
        else if (funct3 == 3'b100) begin  // LBU
          alu_sel = 5'b0;
          mem_op = 4'b1011;
        end
        else if (funct3 == 3'b000) begin  // LB
          alu_sel = 5'b0;
          mem_op = 4'b1100;
        end
        else begin
          `ifndef SYNTHESIS
            $display("Invalid instruction funct3: I-Type");
          `endif
        end
      end
      7'b1101111: begin // JAL
        imm      = imm_j;
        op_A_sel = 1'b1;
        op_B_sel = 1'b1;
        alu_sel  = 5'b0;
        wr_gpr_sel   = 2'b10;
        is_flow_ctrl = 1'b1;
      end
      7'b1100011: begin
        gpr_en   = 1'b0;
        imm      = imm_b;
        op_A_sel = 1'b0;
        op_B_sel = 1'b0;
        is_flow_ctrl = 1'b1;
        wr_gpr_sel   = 2'b11;
        if (funct3 == 3'b000)       alu_sel = 5'b01100;       // BEQ
        else if (funct3 == 3'b001)  alu_sel = 5'b01101;       // BNE
        else if (funct3 == 3'b100)  alu_sel = 5'b10000;       // BLT
        else if (funct3 == 3'b110)  alu_sel = 5'b10001;       // BLTU
        else if (funct3 == 3'b101)  alu_sel = 5'b01110;       // BGE
        else if (funct3 == 3'b111)  alu_sel = 5'b01111;       // BGEU
        else begin
          `ifndef SYNTHESIS
            $display("Invalid instruction funct3: B-Type");
          `endif
        end
      end
      7'b1110011: begin
        op_A_sel = 1'b0;
        op_B_sel = 1'b0;
        alu_sel  = 5'b11111;
        if (funct3 == 3'b010) begin       // CSRRS
          csr_en  = 1'b1;                 // write to CSRs
          imm     = imm_i;
          alu_sel = 5'b10010;
          wr_csr_sel = 1'b1;              // CSR[csr_idx] <- rs1 | CSR[idx]
        end
        else if (funct3 == 3'b001) begin  // CSRRW
          csr_en  = 1'b1;                 // write to CSRs
          imm     = imm_i;
          alu_sel = 5'b10010;
          wr_csr_sel = 1'b0;              // CSR[csr_idx] <- rs1
        end
        else if (instr[31:7] == 25'h0) begin // ECALL
          gpr_en  = 1'b0;
          imm     = 0;
          is_ecall    = 1'b1;
          wr_gpr_sel  = 2'b11;
        end
        else if (instr[31:7] == 25'h604000) begin // MRET
          gpr_en  = 1'b0;
          imm     = 0;
          is_mret     = 1'b1;
          wr_gpr_sel  = 2'b11;
        end
        else if (instr[31:7] == 25'h2000) begin // EBREAK
          gpr_en  = 1'b0;
          imm     = 0;
          wr_gpr_sel  = 2'b11;
        end
        else begin
          `ifndef SYNTHESIS
            $display("Invalid instruction with opcode = 7'b110011");
          `endif
        end
      end
      default: begin
        if(valid_instr) begin
          `ifndef SYNTHESIS
            $display("Invalid instruction opcode");
          `endif
        end
      end
    endcase
  end
endmodule
