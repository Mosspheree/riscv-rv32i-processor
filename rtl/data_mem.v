// =============================================================================
// Module:      data_mem.v
// Project:     RISC-V RV32I 3-Stage Pipelined Processor
// Description: Synchronous Data Memory (Harvard Architecture).
//              Supports byte (LB/SB), halfword (LH/SH), and word (LW/SW)
//              accesses with proper sign/zero extension on reads.
//              On Intel MAX 10, Quartus infers this as Block RAM (BRAM).
//
//              Size: 1024 words × 32-bit = 4 KB data space.
//
// mem_size encoding (funct3):
//   3'b000 - LB  / SB  (signed byte)
//   3'b001 - LH  / SH  (signed halfword)
//   3'b010 - LW  / SW  (word)
//   3'b100 - LBU       (unsigned byte)
//   3'b101 - LHU       (unsigned halfword)
// =============================================================================

`timescale 1ns/1ps

module data_mem #(
    parameter MEM_SIZE = 1024   // Words (32-bit each)
) (
    input  wire        clk,
    input  wire [31:0] addr,
    input  wire [31:0] write_data,
    input  wire        mem_read,
    input  wire        mem_write,
    input  wire [ 2:0] mem_size,
    output reg  [31:0] read_data
);

    reg [31:0] mem [0:MEM_SIZE-1];
    integer i;

    initial begin
        for (i = 0; i < MEM_SIZE; i = i + 1)
            mem[i] = 32'b0;
    end

    wire [9:0] word_addr = addr[11:2];
    wire [1:0] byte_off  = addr[1:0];

    // ── Synchronous Write ─────────────────────────────────────────────────
    always @(posedge clk) begin
        if (mem_write) begin
            case (mem_size)
                3'b000: begin // SB
                    case (byte_off)
                        2'b00: mem[word_addr][ 7: 0] <= write_data[7:0];
                        2'b01: mem[word_addr][15: 8] <= write_data[7:0];
                        2'b10: mem[word_addr][23:16] <= write_data[7:0];
                        2'b11: mem[word_addr][31:24] <= write_data[7:0];
                    endcase
                end
                3'b001: begin // SH
                    case (byte_off[1])
                        1'b0: mem[word_addr][15: 0] <= write_data[15:0];
                        1'b1: mem[word_addr][31:16] <= write_data[15:0];
                    endcase
                end
                3'b010: mem[word_addr] <= write_data; // SW
                default: mem[word_addr] <= write_data;
            endcase
        end
    end

    // ── Combinational Read with Sign/Zero Extension ───────────────────────
    always @(*) begin
        if (mem_read) begin
            case (mem_size)
                3'b000: begin // LB (signed)
                    case (byte_off)
                        2'b00: read_data = {{24{mem[word_addr][ 7]}}, mem[word_addr][ 7: 0]};
                        2'b01: read_data = {{24{mem[word_addr][15]}}, mem[word_addr][15: 8]};
                        2'b10: read_data = {{24{mem[word_addr][23]}}, mem[word_addr][23:16]};
                        2'b11: read_data = {{24{mem[word_addr][31]}}, mem[word_addr][31:24]};
                    endcase
                end
                3'b001: begin // LH (signed)
                    case (byte_off[1])
                        1'b0: read_data = {{16{mem[word_addr][15]}}, mem[word_addr][15: 0]};
                        1'b1: read_data = {{16{mem[word_addr][31]}}, mem[word_addr][31:16]};
                    endcase
                end
                3'b010: read_data = mem[word_addr]; // LW
                3'b100: begin // LBU (unsigned)
                    case (byte_off)
                        2'b00: read_data = {24'b0, mem[word_addr][ 7: 0]};
                        2'b01: read_data = {24'b0, mem[word_addr][15: 8]};
                        2'b10: read_data = {24'b0, mem[word_addr][23:16]};
                        2'b11: read_data = {24'b0, mem[word_addr][31:24]};
                    endcase
                end
                3'b101: begin // LHU (unsigned)
                    case (byte_off[1])
                        1'b0: read_data = {16'b0, mem[word_addr][15: 0]};
                        1'b1: read_data = {16'b0, mem[word_addr][31:16]};
                    endcase
                end
                default: read_data = mem[word_addr];
            endcase
        end else begin
            read_data = 32'b0;
        end
    end

endmodule
