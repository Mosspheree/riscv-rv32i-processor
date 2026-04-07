// =============================================================================
// Module:      alu.v
// Project:     RISC-V RV32I 3-Stage Pipelined Processor
// Description: 32-bit ALU supporting all RV32I arithmetic, logical,
//              shift, and comparison operations.
//
// ALU Operation Encoding (alu_ctrl):
//   4'b0000 - ADD
//   4'b0001 - SUB
//   4'b0010 - AND
//   4'b0011 - OR
//   4'b0100 - XOR
//   4'b0101 - SLL  (Shift Left Logical)
//   4'b0110 - SRL  (Shift Right Logical)
//   4'b0111 - SRA  (Shift Right Arithmetic)
//   4'b1000 - SLT  (Set Less Than, signed)
//   4'b1001 - SLTU (Set Less Than, unsigned)
//   4'b1010 - LUI passthrough (result = operand_b)
// =============================================================================

`timescale 1ns/1ps

module alu (
    input  wire [31:0] operand_a,   // RS1 or PC
    input  wire [31:0] operand_b,   // RS2 or Immediate
    input  wire [ 3:0] alu_ctrl,    // Operation select
    output reg  [31:0] result,      // ALU result
    output wire        zero         // Zero flag (used for branches)
);

    assign zero = (result == 32'b0);

    always @(*) begin
        case (alu_ctrl)
            4'b0000: result = operand_a + operand_b;                            // ADD
            4'b0001: result = operand_a - operand_b;                            // SUB
            4'b0010: result = operand_a & operand_b;                            // AND
            4'b0011: result = operand_a | operand_b;                            // OR
            4'b0100: result = operand_a ^ operand_b;                            // XOR
            4'b0101: result = operand_a << operand_b[4:0];                      // SLL
            4'b0110: result = operand_a >> operand_b[4:0];                      // SRL
            4'b0111: result = $signed(operand_a) >>> operand_b[4:0];            // SRA
            4'b1000: result = ($signed(operand_a) < $signed(operand_b)) ? 32'b1 : 32'b0; // SLT
            4'b1001: result = (operand_a < operand_b) ? 32'b1 : 32'b0;         // SLTU
            4'b1010: result = operand_b;                                        // LUI/AUIPC passthrough
            default: result = 32'b0;
        endcase
    end

endmodule
