// =============================================================================
// Module:      control_unit.v
// Project:     RISC-V RV32I 3-Stage Pipelined Processor
// Description: Main decode stage control unit. Takes the instruction opcode,
//              funct3, and funct7 fields and produces all pipeline control
//              signals including ALU operation, memory access, register
//              writeback, and branch/jump control.
//
// RV32I Opcode Map:
//   7'b0110011 - R-type  (ADD, SUB, AND, OR, XOR, SLL, SRL, SRA, SLT, SLTU)
//   7'b0010011 - I-type  (ADDI, ANDI, ORI, XORI, SLLI, SRLI, SRAI, SLTI, SLTIU)
//   7'b0000011 - LOAD    (LW, LH, LB, LHU, LBU)
//   7'b0100011 - STORE   (SW, SH, SB)
//   7'b1100011 - BRANCH  (BEQ, BNE, BLT, BGE, BLTU, BGEU)
//   7'b1101111 - JAL
//   7'b1100111 - JALR
//   7'b0110111 - LUI
//   7'b0010111 - AUIPC
// =============================================================================

`timescale 1ns/1ps

module control_unit (
    input  wire [ 6:0] opcode,
    input  wire [ 2:0] funct3,
    input  wire [ 6:0] funct7,

    output reg  [ 3:0] alu_ctrl,    // ALU operation select
    output reg  [ 2:0] imm_sel,     // Immediate format
    output reg         reg_write,   // Enable register writeback
    output reg         mem_read,    // Enable data memory read
    output reg         mem_write,   // Enable data memory write
    output reg  [ 2:0] mem_size,    // Memory access width (funct3)
    output reg         branch,      // Instruction is a branch
    output reg  [ 2:0] branch_type, // Branch condition (funct3)
    output reg         jump,        // JAL / JALR
    output reg         jump_reg,    // JALR (uses RS1 for target)
    output reg         alu_src,     // 0=RS2, 1=Immediate
    output reg         pc_src,      // 0=RS1, 1=PC  (ALU operand A)
    output reg         wb_sel,      // 0=ALU result, 1=Mem data
    output reg         lui_sel,     // LUI: write imm directly
    output reg         invalid_instr
);

    // imm_sel encoding (matches imm_gen.v)
    localparam IMM_I = 3'b000;
    localparam IMM_S = 3'b001;
    localparam IMM_B = 3'b010;
    localparam IMM_U = 3'b011;
    localparam IMM_J = 3'b100;

    // ALU ctrl (matches alu.v)
    localparam ALU_ADD  = 4'b0000;
    localparam ALU_SUB  = 4'b0001;
    localparam ALU_AND  = 4'b0010;
    localparam ALU_OR   = 4'b0011;
    localparam ALU_XOR  = 4'b0100;
    localparam ALU_SLL  = 4'b0101;
    localparam ALU_SRL  = 4'b0110;
    localparam ALU_SRA  = 4'b0111;
    localparam ALU_SLT  = 4'b1000;
    localparam ALU_SLTU = 4'b1001;
    localparam ALU_PASS = 4'b1010; // pass operand_b (LUI/AUIPC)

    always @(*) begin
        // Safe defaults
        alu_ctrl     = ALU_ADD;
        imm_sel      = IMM_I;
        reg_write    = 1'b0;
        mem_read     = 1'b0;
        mem_write    = 1'b0;
        mem_size     = funct3;
        branch       = 1'b0;
        branch_type  = funct3;
        jump         = 1'b0;
        jump_reg     = 1'b0;
        alu_src      = 1'b0;
        pc_src       = 1'b1; // default PC-relative
        wb_sel       = 1'b0;
        lui_sel      = 1'b0;
        invalid_instr = 1'b0;

        case (opcode)
            // ── R-type ───────────────────────────────────────────────────
            7'b0110011: begin
                reg_write = 1'b1;
                alu_src   = 1'b0; // RS2
                pc_src    = 1'b0;
                case ({funct7[5], funct3})
                    4'b0_000: alu_ctrl = ALU_ADD;
                    4'b1_000: alu_ctrl = ALU_SUB;
                    4'b0_001: alu_ctrl = ALU_SLL;
                    4'b0_010: alu_ctrl = ALU_SLT;
                    4'b0_011: alu_ctrl = ALU_SLTU;
                    4'b0_100: alu_ctrl = ALU_XOR;
                    4'b0_101: alu_ctrl = ALU_SRL;
                    4'b1_101: alu_ctrl = ALU_SRA;
                    4'b0_110: alu_ctrl = ALU_OR;
                    4'b0_111: alu_ctrl = ALU_AND;
                    default:  invalid_instr = 1'b1;
                endcase
            end

            // ── I-type ALU ────────────────────────────────────────────────
            7'b0010011: begin
                reg_write = 1'b1;
                alu_src   = 1'b1; // Immediate
                pc_src    = 1'b0;
                imm_sel   = IMM_I;
                case (funct3)
                    3'b000: alu_ctrl = ALU_ADD;  // ADDI
                    3'b010: alu_ctrl = ALU_SLT;  // SLTI
                    3'b011: alu_ctrl = ALU_SLTU; // SLTIU
                    3'b100: alu_ctrl = ALU_XOR;  // XORI
                    3'b110: alu_ctrl = ALU_OR;   // ORI
                    3'b111: alu_ctrl = ALU_AND;  // ANDI
                    3'b001: alu_ctrl = ALU_SLL;  // SLLI
                    3'b101: alu_ctrl = funct7[5] ? ALU_SRA : ALU_SRL; // SRAI/SRLI
                    default: invalid_instr = 1'b1;
                endcase
            end

            // ── LOAD ─────────────────────────────────────────────────────
            7'b0000011: begin
                reg_write = 1'b1;
                mem_read  = 1'b1;
                alu_src   = 1'b1;
                pc_src    = 1'b0;
                imm_sel   = IMM_I;
                wb_sel    = 1'b1;
                alu_ctrl  = ALU_ADD;
            end

            // ── STORE ────────────────────────────────────────────────────
            7'b0100011: begin
                mem_write = 1'b1;
                alu_src   = 1'b1;
                pc_src    = 1'b0;
                imm_sel   = IMM_S;
                alu_ctrl  = ALU_ADD;
            end

            // ── BRANCH ───────────────────────────────────────────────────
            7'b1100011: begin
                branch      = 1'b1;
                alu_src     = 1'b0;
                pc_src      = 1'b0;
                imm_sel     = IMM_B;
                alu_ctrl    = ALU_SUB; // Compare via subtraction
                branch_type = funct3;
            end

            // ── JAL ──────────────────────────────────────────────────────
            7'b1101111: begin
                reg_write = 1'b1;
                jump      = 1'b1;
                imm_sel   = IMM_J;
                pc_src    = 1'b1; // PC + imm
                alu_ctrl  = ALU_ADD;
            end

            // ── JALR ─────────────────────────────────────────────────────
            7'b1100111: begin
                reg_write = 1'b1;
                jump      = 1'b1;
                jump_reg  = 1'b1;
                alu_src   = 1'b1;
                pc_src    = 1'b0; // RS1 + imm
                imm_sel   = IMM_I;
                alu_ctrl  = ALU_ADD;
            end

            // ── LUI ──────────────────────────────────────────────────────
            7'b0110111: begin
                reg_write = 1'b1;
                alu_src   = 1'b1;
                imm_sel   = IMM_U;
                alu_ctrl  = ALU_PASS;
                lui_sel   = 1'b1;
            end

            // ── AUIPC ────────────────────────────────────────────────────
            7'b0010111: begin
                reg_write = 1'b1;
                alu_src   = 1'b1;
                pc_src    = 1'b1;
                imm_sel   = IMM_U;
                alu_ctrl  = ALU_ADD;
            end

            default: begin
                invalid_instr = 1'b1;
            end
        endcase
    end

endmodule
