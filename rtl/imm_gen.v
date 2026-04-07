// =============================================================================
// Module:      imm_gen.v
// Project:     RISC-V RV32I 3-Stage Pipelined Processor
// Description: Extracts and sign-extends immediates for all RV32I formats:
//
//   I-type  [LOAD, JALR, OP-IMM]:  instr[31:20] sign-extended
//   S-type  [STORE]:               {instr[31:25], instr[11:7]} sign-extended
//   B-type  [BRANCH]:              {instr[31],instr[7],instr[30:25],instr[11:8],1'b0}
//   U-type  [LUI, AUIPC]:          {instr[31:12], 12'b0}
//   J-type  [JAL]:                 {instr[31],instr[19:12],instr[20],instr[30:21],1'b0}
// =============================================================================

`timescale 1ns/1ps

module imm_gen (
    input  wire [31:0] instruction,
    input  wire [ 2:0] imm_sel,     // Selects immediate format
    output reg  [31:0] imm_out
);

    // imm_sel encoding
    localparam IMM_I = 3'b000;
    localparam IMM_S = 3'b001;
    localparam IMM_B = 3'b010;
    localparam IMM_U = 3'b011;
    localparam IMM_J = 3'b100;

    always @(*) begin
        case (imm_sel)
            IMM_I: imm_out = {{20{instruction[31]}}, instruction[31:20]};

            IMM_S: imm_out = {{20{instruction[31]}},
                               instruction[31:25],
                               instruction[11:7]};

            IMM_B: imm_out = {{19{instruction[31]}},
                               instruction[31],
                               instruction[7],
                               instruction[30:25],
                               instruction[11:8],
                               1'b0};

            IMM_U: imm_out = {instruction[31:12], 12'b0};

            IMM_J: imm_out = {{11{instruction[31]}},
                               instruction[31],
                               instruction[19:12],
                               instruction[20],
                               instruction[30:21],
                               1'b0};

            default: imm_out = 32'b0;
        endcase
    end

endmodule
