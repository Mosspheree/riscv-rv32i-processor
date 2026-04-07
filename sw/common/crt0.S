/* =============================================================================
 * crt0.S — C Runtime Startup for RISC-V RV32I Bare-Metal
 *
 * Responsibilities:
 *   1. Set stack pointer to top of DMEM
 *   2. Copy .data section from IMEM load address to DMEM run address
 *   3. Zero-initialize .bss section
 *   4. Call main()
 *   5. Infinite loop on return (halt)
 * ============================================================================= */

    .section .text.init, "ax"
    .global  _start
    .type    _start, @function

_start:
    /* ── 1. Set stack pointer ────────────────────────────────────────── */
    la   sp, _stack_top

    /* ── 2. Copy .data from IMEM (LMA) to DMEM (VMA) ─────────────────── */
    la   a0, _data_load     /* source: load address in IMEM */
    la   a1, _data_start    /* destination: VMA in DMEM     */
    la   a2, _data_end
    beq  a1, a2, .Lbss_init /* skip if .data is empty */

.Lcopy_data:
    lw   t0, 0(a0)
    sw   t0, 0(a1)
    addi a0, a0, 4
    addi a1, a1, 4
    blt  a1, a2, .Lcopy_data

    /* ── 3. Zero .bss ────────────────────────────────────────────────── */
.Lbss_init:
    la   a0, _bss_start
    la   a1, _bss_end
    beq  a0, a1, .Lcall_main

.Lzero_bss:
    sw   zero, 0(a0)
    addi a0, a0, 4
    blt  a0, a1, .Lzero_bss

    /* ── 4. Call main ────────────────────────────────────────────────── */
.Lcall_main:
    li   a0, 0              /* argc = 0 */
    li   a1, 0              /* argv = NULL */
    call main

    /* ── 5. Halt (spin forever) ──────────────────────────────────────── */
.Lhalt:
    j    .Lhalt

    .size _start, . - _start
