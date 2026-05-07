// =============================================================================
// Module:      uart_tx.v
// Project:     RISC-V RV32I 3-Stage Pipelined Processor
// Description: Memory-mapped UART transmitter (8N1, no parity).
//
// Memory Map (base address set by top.v):
//   +0x00  UART_DATA   [W]  Write byte to transmit (triggers send)
//   +0x04  UART_STATUS [R]  Bit 0 = TX busy (1=busy, 0=ready)
//
// Baud Rate:
//   baud_div = clk_freq / baud_rate - 1
//   Default: 50 MHz / 115200 - 1 ≈ 434
//   Override with BAUD_DIV parameter at instantiation.
//
// Frame format: 1 start bit | 8 data bits (LSB first) | 1 stop bit
//
// Usage from C (with memory-mapped I/O):
//   volatile uint32_t *uart_data   = (uint32_t*)0x00010000;
//   volatile uint32_t *uart_status = (uint32_t*)0x00010004;
//   while (*uart_status & 1);   // wait ready
//   *uart_data = 'H';
// =============================================================================

`timescale 1ns/1ps

module uart_tx #(
    parameter BAUD_DIV = 434    // 50 MHz / 115200 - 1
) (
    input  wire        clk,
    input  wire        rst_n,

    // Memory-mapped interface (from processor data bus)
    input  wire [31:0] addr,
    input  wire [31:0] write_data,
    input  wire        mem_write,
    input  wire        mem_read,
    output reg  [31:0] read_data,
    output wire        cs,          // Chip select (address decode)

    // Physical UART pin
    output reg         tx,

    // Status
    output wire        tx_busy
);

    // ── Address Decode ────────────────────────────────────────────────────
    // UART lives at 0x00010000 – 0x00010007
    localparam BASE_ADDR = 32'h00010000;
    assign cs = (addr[31:3] == BASE_ADDR[31:3]);

    // ── Baud Rate Generator ───────────────────────────────────────────────
    reg [15:0] baud_cnt;
    wire baud_tick = (baud_cnt == 16'b0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            baud_cnt <= BAUD_DIV[15:0];
        else if (baud_tick)
            baud_cnt <= BAUD_DIV[15:0];
        else
            baud_cnt <= baud_cnt - 1'b1;
    end

    // ── TX Shift Register & State ─────────────────────────────────────────
    reg [9:0] shift_reg;   // {stop, data[7:0], start}
    reg [3:0] bit_cnt;     // 0–9 (10 bits total)
    reg       busy;

    assign tx_busy = busy;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx        <= 1'b1;   // Idle high
            busy      <= 1'b0;
            bit_cnt   <= 4'd0;
            shift_reg <= 10'h3FF;
            read_data <= 32'b0;
        end else begin
            // Read: status register
            if (cs && mem_read) begin
                if (addr[2] == 1'b0)
                    read_data <= 32'b0;           // UART_DATA is write-only, reads back 0
                else
                    read_data <= {31'b0, busy};   // UART_STATUS: bit 0 = tx_busy
            end

            // Write: load byte and start transmission
            if (cs && mem_write && !addr[2] && !busy) begin
                // {stop=1, data[7:0], start=0}
                shift_reg <= {1'b1, write_data[7:0], 1'b0};
                bit_cnt   <= 4'd0;
                busy      <= 1'b1;
            end

            // Shift out on baud tick
            if (busy && baud_tick) begin
                tx        <= shift_reg[0];
                shift_reg <= {1'b1, shift_reg[9:1]};
                bit_cnt   <= bit_cnt + 1'b1;
                if (bit_cnt == 4'd9) begin
                    busy    <= 1'b0;
                    bit_cnt <= 4'd0;
                    tx      <= 1'b1;  // Return to idle
                end
            end
        end
    end

endmodule
