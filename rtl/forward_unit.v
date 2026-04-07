// =============================================================================
// Module:      forward_unit.v
// Project:     RISC-V RV32I 3-Stage Pipelined Processor
// Description: Data forwarding unit. Detects Read-After-Write (RAW) hazards
//              that CAN be resolved by forwarding (as opposed to stalling).
//
// In a 3-stage pipeline (IF | ID | EX/WB) there is only one forwarding
// scenario that matters:
//
//   Cycle N:   instr A in EX/WB writes rd_A
//   Cycle N+1: instr B in EX/WB reads rs1 or rs2 == rd_A
//              → The register file's write-first transparency handles this
//                ONLY if the write completes before the read is sampled.
//                With synchronous BRAM-style register files the result of
//                the write in cycle N is available to the combinational read
//                in cycle N+1 through the write-first path in reg_file.v.
//
// The critical remaining case is a LOAD followed immediately by an
// instruction that uses the loaded value. The hazard_unit.v already inserts
// one stall bubble for this, so by the time the dependent instruction
// reaches EX/WB the load result is in the register file and the write-first
// path delivers it correctly.
//
// This module handles a subtler case: when the pipeline is extended to
// include an explicit MEM stage (future 4-stage upgrade) or when the
// register file does NOT implement write-first. It provides explicit mux
// select signals so riscv_core.v can choose the right operand source.
//
// Forward select encoding:
//   2'b00 — use value from register file (no forwarding needed)
//   2'b01 — forward from EX/WB writeback result (previous instruction)
//   2'b10 — reserved for MEM→EX path (4-stage extension)
// =============================================================================

`timescale 1ns/1ps

module forward_unit (
    // Current instruction in EX/WB (the consumer)
    input  wire [ 4:0] ex_rs1,
    input  wire [ 4:0] ex_rs2,

    // Previous instruction writeback (the producer, one cycle ahead)
    input  wire [ 4:0] wb_rd,
    input  wire        wb_reg_write,

    // Forward select outputs
    output wire [1:0]  fwd_a,   // Mux select for ALU operand A
    output wire [1:0]  fwd_b    // Mux select for ALU operand B
);

    // Forward A: if previous instruction writes a non-zero register that
    // matches the current instruction's RS1, forward the writeback value.
    assign fwd_a = (wb_reg_write && (wb_rd != 5'b0) && (wb_rd == ex_rs1))
                   ? 2'b01 : 2'b00;

    // Forward B: same logic for RS2
    assign fwd_b = (wb_reg_write && (wb_rd != 5'b0) && (wb_rd == ex_rs2))
                   ? 2'b01 : 2'b00;

endmodule
