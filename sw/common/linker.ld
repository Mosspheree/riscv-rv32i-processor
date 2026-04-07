/* =============================================================================
 * linker.ld — RISC-V RV32I Bare-Metal Linker Script
 * Target: riscv_core on Intel MAX 10 FPGA
 *
 * Memory Layout:
 *   INSTR_MEM : 0x00000000 – 0x00000FFF  (4 KB, BRAM ROM)
 *   DATA_MEM  : 0x00001000 – 0x00001FFF  (4 KB, BRAM RAM)
 *   PERIPH    : 0x00010000+              (memory-mapped I/O)
 *
 * Stack: grows downward from top of DATA_MEM (0x00002000)
 * ============================================================================= */

MEMORY {
    IMEM (rx)  : ORIGIN = 0x00000000, LENGTH = 4K
    DMEM (rwx) : ORIGIN = 0x00001000, LENGTH = 4K
}

ENTRY(_start)

SECTIONS {
    /* ── Text (instructions) ───────────────────────────────────────────── */
    .text : {
        KEEP(*(.text.init))     /* _start must be first */
        *(.text .text.*)
        *(.rodata .rodata.*)
        . = ALIGN(4);
    } > IMEM

    /* ── Initialized data (copied from IMEM to DMEM by crt0) ───────────── */
    .data : {
        _data_start = .;
        *(.data .data.*)
        . = ALIGN(4);
        _data_end = .;
    } > DMEM AT > IMEM

    _data_load = LOADADDR(.data);   /* LMA: where it lives in IMEM */

    /* ── Zero-initialized BSS ────────────────────────────────────────────── */
    .bss : {
        _bss_start = .;
        *(.bss .bss.*)
        *(COMMON)
        . = ALIGN(4);
        _bss_end = .;
    } > DMEM

    /* ── Stack pointer initial value ────────────────────────────────────── */
    _stack_top = ORIGIN(DMEM) + LENGTH(DMEM);
}
