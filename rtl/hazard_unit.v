// =============================================================================
// Module:      hazard_unit.v
// Project:     RISC-V RV32I 3-Stage Pipelined Processor
// Description: Detects data and control hazards in the 3-stage pipeline.
//
// Data Hazard (Load-Use):
//   When an instruction in EX/WB is a LOAD and the following instruction
//   in ID reads the same destination register, we must stall 1 cycle.
//   This is the only RAW case that cannot be resolved by the register
//   file's write-first transparency (load result not available until
//   end of EX/WB stage).
//
// Control Hazard (Branch/Jump):
//   Branch/jump targets are resolved in EX/WB. The instruction fetched
//   during the branch's ID and EX stages must be flushed (turned into
//   a NOP bubble) when a taken branch or jump is detected.
//
// Stall Logic:
//   - PC and IF/ID register: hold (stall)
//   - ID/EX register: insert NOP (flush the hazard slot)
// =============================================================================

`timescale 1ns/1ps

module hazard_unit (
    // From ID stage (instruction being decoded)
    input  wire [ 4:0] id_rs1,
    input  wire [ 4:0] id_rs2,

    // From EX/WB stage (instruction currently executing)
    input  wire [ 4:0] ex_rd,
    input  wire        ex_mem_read,  // EX instruction is a LOAD
    input  wire        ex_reg_write, // EX instruction writes a register
    input  wire        ex_branch,
    input  wire        ex_jump,
    input  wire        branch_taken, // From branch comparator

    // Stall and flush outputs
    output wire        pc_stall,     // Hold PC
    output wire        if_id_stall,  // Hold IF/ID pipeline register
    output wire        id_ex_flush,  // Flush ID/EX (insert NOP)
    output wire        if_id_flush   // Flush IF/ID (taken branch/jump)
);

    // Load-use hazard: stall when EX stage is a LOAD and ID reads same reg
    wire load_use_hazard = ex_mem_read &&
                           ((ex_rd == id_rs1 && id_rs1 != 5'b0) ||
                            (ex_rd == id_rs2 && id_rs2 != 5'b0));

    // Control hazard: flush when a branch is taken or a jump executes
    wire control_hazard = branch_taken || ex_jump;

    assign pc_stall    =  load_use_hazard;
    assign if_id_stall =  load_use_hazard;
    assign id_ex_flush =  load_use_hazard || control_hazard;
    assign if_id_flush =  control_hazard;

endmodule
