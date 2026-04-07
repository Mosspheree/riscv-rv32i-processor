// =============================================================================
// Module:      reg_file.v
// Project:     RISC-V RV32I 3-Stage Pipelined Processor
// Description: 32 x 32-bit register file.
//              - x0 is hardwired to zero (per RV32I spec).
//              - Dual asynchronous read ports.
//              - Single synchronous write port (write on rising clock edge).
//              - Read-after-write within same cycle: forwarded immediately
//                (write-first / transparent read) to aid hazard handling.
// =============================================================================

`timescale 1ns/1ps

module reg_file (
    input  wire        clk,
    input  wire        rst_n,

    // Read port A (RS1)
    input  wire [ 4:0] rs1_addr,
    output wire [31:0] rs1_data,

    // Read port B (RS2)
    input  wire [ 4:0] rs2_addr,
    output wire [31:0] rs2_data,

    // Write port
    input  wire [ 4:0] rd_addr,
    input  wire [31:0] rd_data,
    input  wire        reg_write
);

    reg [31:0] registers [0:31];
    integer i;

    // Synchronous write — x0 stays zero
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1)
                registers[i] <= 32'b0;
        end else if (reg_write && rd_addr != 5'b0) begin
            registers[rd_addr] <= rd_data;
        end
    end

    // Asynchronous reads with write-first transparency
    assign rs1_data = (rs1_addr == 5'b0) ? 32'b0 :
                      (reg_write && (rd_addr == rs1_addr)) ? rd_data :
                      registers[rs1_addr];

    assign rs2_data = (rs2_addr == 5'b0) ? 32'b0 :
                      (reg_write && (rd_addr == rs2_addr)) ? rd_data :
                      registers[rs2_addr];

endmodule
