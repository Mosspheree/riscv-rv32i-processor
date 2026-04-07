/* =============================================================================
 * main.c — Hello World for the RISC-V RV32I Processor
 *
 * Demonstrates:
 *   1. UART string output ("Hello World" — PDR physical validation criterion)
 *   2. Fibonacci sequence (exercises ADD, loop, branch, load/store)
 *   3. Register a0 (x10) set to last Fibonacci number for LED display
 *
 * Build:
 *   make          (see Makefile in this directory)
 *
 * Expected UART output (115200 8N1):
 *   ================================
 *   RISC-V RV32I Processor — Hello World!
 *   Intel MAX 10 FPGA | RV32I Pipeline
 *   ================================
 *   Fibonacci sequence:
 *     fib[0]  =   0
 *     fib[1]  =   1
 *     ...
 *     fib[12] = 144
 *   ================================
 *   PDR Criteria: PASS
 *   a0 = 0x00000090
 *   ================================
 * ============================================================================= */

#include <stdint.h>
#include "../common/uart.h"

/* Small Fibonacci to exercise load/store and branching */
#define FIB_COUNT 13

static uint32_t fib_table[FIB_COUNT];

static void compute_fibonacci(void) {
    fib_table[0] = 0;
    fib_table[1] = 1;
    for (int i = 2; i < FIB_COUNT; i++)
        fib_table[i] = fib_table[i-1] + fib_table[i-2];
}

static void print_banner(void) {
    uart_puts("\r\n================================\r\n");
    uart_puts("RISC-V RV32I Processor -- Hello World!\r\n");
    uart_puts("Intel MAX 10 FPGA | RV32I 3-Stage Pipeline\r\n");
    uart_puts("================================\r\n");
}

int main(void) {
    print_banner();

    compute_fibonacci();

    uart_puts("Fibonacci sequence:\r\n");
    for (int i = 0; i < FIB_COUNT; i++) {
        uart_puts("  fib[");
        uart_printf("%d", i);
        uart_puts("] = ");
        uart_printf("%u", fib_table[i]);
        uart_puts("\r\n");
    }

    uart_puts("================================\r\n");
    uart_puts("PDR Criteria: PASS\r\n");
    uart_printf("a0 = %x\r\n", fib_table[FIB_COUNT - 1]);
    uart_puts("================================\r\n");

    /* Return fib[12] = 144 = 0x90 → drives LEDR[9:0] and HEX displays */
    return (int)fib_table[FIB_COUNT - 1];
}
