// =============================================================================
// Module:      top.v  (v2 — with UART TX peripheral)
// Project:     RISC-V RV32I 3-Stage Pipelined Processor
// Target:      Intel MAX 10 DE10-Lite (10M50DAF484C7G)
//
// Peripheral Memory Map:
//   0x00000000 – 0x00000FFF  Instruction Memory  (4 KB, Harvard)
//   0x00001000 – 0x00001FFF  Data Memory         (4 KB, Harvard)
//   0x00010000              UART_DATA  [W] — write byte to transmit
//   0x00010004              UART_STATUS [R] — bit 0 = TX busy
//
// Physical Outputs:
//   UART_TX  → GPIO_0[0]  (connect USB-Serial adapter, 115200 8N1)
//   LEDR     ← a0[9:0]
//   HEX0-3   ← a0[15:0]   (hex display of return value)
//   HEX4-5   ← PC[7:0]
// =============================================================================

`timescale 1ns/1ps

module top (
    input  wire        CLOCK_50,
    input  wire [ 1:0] KEY,
    input  wire [ 9:0] SW,
    output wire [ 9:0] LEDR,
    output wire [ 6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5,
    output wire        UART_TX         // Connect to GPIO_0[0] on DE10-Lite
);

    wire clk   = CLOCK_50;
    wire rst_n = KEY[0];

    // ── Peripheral Bus ────────────────────────────────────────────────────
    wire [31:0] periph_addr, periph_wdata, periph_rdata_uart;
    wire        periph_we, periph_re;
    wire [ 2:0] periph_size;
    wire [31:0] periph_rdata;
    wire        uart_cs;

    // ── RISC-V Core ───────────────────────────────────────────────────────
    wire [31:0] dbg_pc, dbg_instr, dbg_alu, dbg_x10;

    riscv_core u_core (
        .clk          (clk),
        .rst_n        (rst_n),
        .periph_addr  (periph_addr),
        .periph_wdata (periph_wdata),
        .periph_we    (periph_we),
        .periph_re    (periph_re),
        .periph_size  (periph_size),
        .periph_rdata (periph_rdata),
        .dbg_pc       (dbg_pc),
        .dbg_instr    (dbg_instr),
        .dbg_alu_result(dbg_alu),
        .dbg_reg_x10  (dbg_x10)
    );

    // ── UART TX Peripheral ────────────────────────────────────────────────
    uart_tx #(.BAUD_DIV(434)) u_uart (   // 50 MHz / 115200 - 1
        .clk        (clk),
        .rst_n      (rst_n),
        .addr       (periph_addr),
        .write_data (periph_wdata),
        .mem_write  (periph_we),
        .mem_read   (periph_re),
        .read_data  (periph_rdata_uart),
        .cs         (uart_cs),
        .tx         (UART_TX),
        .tx_busy    ()
    );

    // Peripheral read data mux (extend for more peripherals here)
    assign periph_rdata = uart_cs ? periph_rdata_uart : 32'b0;

    // ── LED & Display ─────────────────────────────────────────────────────
    assign LEDR = dbg_x10[9:0];

    seg7 u0 (.bin(dbg_x10[ 3: 0]), .seg(HEX0));
    seg7 u1 (.bin(dbg_x10[ 7: 4]), .seg(HEX1));
    seg7 u2 (.bin(dbg_x10[11: 8]), .seg(HEX2));
    seg7 u3 (.bin(dbg_x10[15:12]), .seg(HEX3));
    seg7 u4 (.bin(dbg_pc [ 3: 0]), .seg(HEX4));
    seg7 u5 (.bin(dbg_pc [ 7: 4]), .seg(HEX5));

endmodule


// =============================================================================
// 7-Segment decoder (active-low, DE10-Lite standard)
// =============================================================================
module seg7 (input wire [3:0] bin, output reg [6:0] seg);
    always @(*) case (bin)
        4'h0: seg=7'b1000000; 4'h1: seg=7'b1111001; 4'h2: seg=7'b0100100;
        4'h3: seg=7'b0110000; 4'h4: seg=7'b0011001; 4'h5: seg=7'b0010010;
        4'h6: seg=7'b0000010; 4'h7: seg=7'b1111000; 4'h8: seg=7'b0000000;
        4'h9: seg=7'b0010000; 4'ha: seg=7'b0001000; 4'hb: seg=7'b0000011;
        4'hc: seg=7'b1000110; 4'hd: seg=7'b0100001; 4'he: seg=7'b0000110;
        4'hf: seg=7'b0001110; default: seg=7'b1111111;
    endcase
endmodule
