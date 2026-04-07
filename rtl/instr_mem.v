// =============================================================================
// Module:      instr_mem.v
// Project:     RISC-V RV32I 3-Stage Pipelined Processor
// Description: Synchronous Instruction Memory (Harvard Architecture).
//              Implemented as a ROM initialized from a hex file.
//              On Intel MAX 10, Quartus will infer this as Block RAM (BRAM).
//
//              Size: 1024 words × 32-bit = 4 KB instruction space.
//              Address is word-aligned (PC[1:0] always 2'b00).
// =============================================================================

`timescale 1ns/1ps

module instr_mem #(
    parameter MEM_SIZE  = 1024,            // Words (32-bit each)
    parameter MEM_FILE  = "instr_mem.hex"  // Quartus-relative hex init file
) (
    input  wire        clk,
    input  wire [31:0] pc,
    output reg  [31:0] instruction
);

    reg [31:0] mem [0:MEM_SIZE-1];

    initial begin
        // Zero-initialize then load program
        integer i;
        for (i = 0; i < MEM_SIZE; i = i + 1)
            mem[i] = 32'h00000013; // NOP (ADDI x0, x0, 0)
        $readmemh(MEM_FILE, mem);
    end

    // Synchronous read — 1-cycle latency matches pipeline IF stage
    always @(posedge clk) begin
        instruction <= mem[pc[11:2]]; // Word-address (drop byte offset bits)
    end

endmodule
