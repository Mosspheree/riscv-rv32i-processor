/* =============================================================================
 * syscalls.c — Minimal newlib syscall stubs for bare-metal RISC-V
 *
 * Without these, linking against newlib (-lc) or using any function that
 * calls back into the OS (printf, malloc, exit, etc.) fails with:
 *   undefined reference to `_write'
 *   undefined reference to `_sbrk'
 *   etc.
 *
 * _write is wired to the UART so that newlib printf works out of the box.
 * All other stubs return -1 / errno=ENOSYS (operation not supported).
 * ============================================================================= */

#include <sys/stat.h>
#include <sys/types.h>
#include <errno.h>
#include <stdint.h>

/* UART memory-mapped registers (must match uart_tx.v / uart.h) */
#define UART_DATA   (*(volatile uint32_t*)0x00010000UL)
#define UART_STATUS (*(volatile uint32_t*)0x00010004UL)
#define UART_BUSY   (UART_STATUS & 0x1U)

/* ── stdout/stderr → UART ─────────────────────────────────────────────────── */
int _write(int fd, const char *buf, int len) {
    (void)fd;
    for (int i = 0; i < len; i++) {
        while (UART_BUSY);
        UART_DATA = (uint32_t)(unsigned char)buf[i];
    }
    return len;
}

/* ── Heap: grow from end of .bss up to _heap_limit ───────────────────────── */
extern char _bss_end;   /* defined in linker.ld */
static char *heap_ptr = 0;

void *_sbrk(ptrdiff_t incr) {
    if (heap_ptr == 0)
        heap_ptr = &_bss_end;
    char *prev = heap_ptr;
    heap_ptr += incr;
    return (void*)prev;
}

/* ── Stubs that always fail ──────────────────────────────────────────────── */
int _read(int fd, char *buf, int len)        { (void)fd; (void)buf; (void)len; errno = ENOSYS; return -1; }
int _close(int fd)                           { (void)fd; errno = ENOSYS; return -1; }
int _lseek(int fd, int offset, int whence)   { (void)fd; (void)offset; (void)whence; errno = ENOSYS; return -1; }
int _fstat(int fd, struct stat *st)          { (void)fd; (void)st; errno = ENOSYS; return -1; }
int _isatty(int fd)                          { (void)fd; return 1; }
void _exit(int status)                       { (void)status; for(;;); }
int _kill(int pid, int sig)                  { (void)pid; (void)sig; errno = EINVAL; return -1; }
int _getpid(void)                            { return 1; }
