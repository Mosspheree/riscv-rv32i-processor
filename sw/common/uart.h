/* =============================================================================
 * uart.h — Bare-Metal UART Driver for riscv_core
 *
 * Memory-mapped registers:
 *   UART_BASE + 0x00  UART_DATA   [W] write byte to send
 *   UART_BASE + 0x04  UART_STATUS [R] bit 0 = TX busy
 *
 * Include this header in any C file that needs UART output.
 * ============================================================================= */

#ifndef UART_H
#define UART_H

#include <stdint.h>
#include <stdarg.h>

#define UART_BASE    0x00010000UL
#define UART_DATA    (*(volatile uint32_t*)(UART_BASE + 0x00))
#define UART_STATUS  (*(volatile uint32_t*)(UART_BASE + 0x04))
#define UART_BUSY    (UART_STATUS & 0x1)

/* Send a single byte — blocks until TX is ready */
static inline void uart_putc(char c) {
    while (UART_BUSY);
    UART_DATA = (uint32_t)(unsigned char)c;
}

/* Send a null-terminated string */
static inline void uart_puts(const char *s) {
    while (*s) uart_putc(*s++);
}

/* Minimal integer-to-string helpers */
static void _uart_put_uint(uint32_t n, uint32_t base) {
    static const char digits[] = "0123456789ABCDEF";
    char buf[11];
    int  i = 0;
    if (n == 0) { uart_putc('0'); return; }
    while (n) { buf[i++] = digits[n % base]; n /= base; }
    while (i--) uart_putc(buf[i]);
}

/* printf-lite: supports %c %s %d %u %x %p */
static void uart_printf(const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    for (; *fmt; fmt++) {
        if (*fmt != '%') { uart_putc(*fmt); continue; }
        fmt++;
        switch (*fmt) {
            case 'c': uart_putc((char)va_arg(ap, int)); break;
            case 's': uart_puts(va_arg(ap, const char*)); break;
            case 'd': {
                int v = va_arg(ap, int);
                if (v < 0) { uart_putc('-'); v = -v; }
                _uart_put_uint((uint32_t)v, 10);
                break;
            }
            case 'u': _uart_put_uint(va_arg(ap, uint32_t), 10); break;
            case 'x': case 'p':
                uart_puts("0x"); _uart_put_uint(va_arg(ap, uint32_t), 16); break;
            case '%': uart_putc('%'); break;
            default:  uart_putc('%'); uart_putc(*fmt); break;
        }
    }
    va_end(ap);
}

#endif /* UART_H */
