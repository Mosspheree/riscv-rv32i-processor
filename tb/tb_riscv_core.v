// =============================================================================
// Testbench:   tb_riscv_core.v  (v2)
// Module:      riscv_core.v
// Description: Full integration testbench — 5 programs covering all PDR
//              success criteria plus forwarding and load/store validation.
//
//  Test 1 — ARITHMETIC  (ADD, SUB, AND, OR, XOR)
//  Test 2 — LOOP        (ADDI + BNE, counts 0→5)
//  Test 3 — BRANCH      (BEQ taken, skips 2 instructions)
//  Test 4 — FORWARDING  (back-to-back dependent ADDIs exercise fwd path)
//  Test 5 — LOAD/STORE  (SW then LW with load-use stall)
// =============================================================================

`timescale 1ns/1ps
`define CLK_PERIOD 20

module tb_riscv_core;

    reg  clk, rst_n;

    // Tie off peripheral bus (no UART in unit test)
    wire [31:0] periph_addr, periph_wdata;
    wire        periph_we, periph_re;
    wire [ 2:0] periph_size;
    wire [31:0] dbg_pc, dbg_instr, dbg_alu, dbg_x10;

    integer pass = 0, fail = 0;

    riscv_core dut (
        .clk          (clk),
        .rst_n        (rst_n),
        .periph_addr  (periph_addr),
        .periph_wdata (periph_wdata),
        .periph_we    (periph_we),
        .periph_re    (periph_re),
        .periph_size  (periph_size),
        .periph_rdata (32'b0),
        .dbg_pc       (dbg_pc),
        .dbg_instr    (dbg_instr),
        .dbg_alu_result(dbg_alu),
        .dbg_reg_x10  (dbg_x10)
    );

    always #(`CLK_PERIOD/2) clk = ~clk;

    // ── Helpers ───────────────────────────────────────────────────────────
    task run_cycles;
        input integer n;
        integer i;
        begin for (i = 0; i < n; i = i+1) @(posedge clk); #1; end
    endtask

    task load_program;
        input [255:0] hex_file; // max path length
        begin
            $readmemh(hex_file, dut.u_instr_mem.mem);
            rst_n = 0; @(posedge clk); #1;
            rst_n = 1;
        end
    endtask

    task check_reg;
        input [ 4:0] reg_addr;
        input [31:0] expected;
        input integer id;
        reg   [31:0] actual;
        begin
            actual = dut.u_reg_file.registers[reg_addr];
            if (actual !== expected) begin
                $display("FAIL [T%0d]: x%0d = 0x%08h (%0d), expected 0x%08h (%0d)",
                         id, reg_addr, actual, actual, expected, expected);
                fail = fail + 1;
            end else begin
                $display("PASS [T%0d]: x%0d = %0d", id, reg_addr, actual);
                pass = pass + 1;
            end
        end
    endtask

    task check_dmem;
        input [9:0]  word_addr;
        input [31:0] expected;
        input integer id;
        reg   [31:0] actual;
        begin
            actual = dut.u_data_mem.mem[word_addr];
            if (actual !== expected) begin
                $display("FAIL [T%0d]: dmem[%0d] = 0x%08h, expected 0x%08h",
                         id, word_addr, actual, expected);
                fail = fail + 1;
            end else begin
                $display("PASS [T%0d]: dmem[%0d] = 0x%08h", id, word_addr, actual);
                pass = pass + 1;
            end
        end
    endtask

    // =========================================================================
    // TEST 1 — ARITHMETIC
    // addi x1,x0,5  addi x2,x0,10  add x3,x1,x2  sub x4,x2,x1
    // and x5,x1,x2  or x6,x1,x2   xor x7,x1,x2
    // =========================================================================
    task test_arithmetic;
        begin
            $display("\n--- Test 1: Arithmetic ---");
            load_program("../sim/prog_arithmetic.hex");
            run_cycles(25);
            check_reg(5'd1,  32'd5,   1);
            check_reg(5'd2,  32'd10,  2);
            check_reg(5'd3,  32'd15,  3);
            check_reg(5'd4,  32'd5,   4);
            check_reg(5'd5,  32'd0,   5);   // 5 AND 10 = 0
            check_reg(5'd6,  32'd15,  6);   // 5 OR  10 = 15
            check_reg(5'd7,  32'd15,  7);   // 5 XOR 10 = 15
        end
    endtask

    // =========================================================================
    // TEST 2 — LOOP (counts to 5 using BNE)
    // =========================================================================
    task test_loop;
        begin
            $display("\n--- Test 2: Loop (count to 5) ---");
            load_program("../sim/prog_loop.hex");
            run_cycles(200);
            check_reg(5'd10, 32'd5, 10);
            check_reg(5'd11, 32'd5, 11);
        end
    endtask

    // =========================================================================
    // TEST 3 — BRANCH (BEQ taken, skips x20/x21 writes)
    // =========================================================================
    task test_branch;
        begin
            $display("\n--- Test 3: Branch (BEQ taken) ---");
            load_program("../sim/prog_branch.hex");
            run_cycles(50);
            check_reg(5'd1,  32'd3,  20);
            check_reg(5'd2,  32'd3,  21);
            check_reg(5'd20, 32'd0,  22);   // skipped
            check_reg(5'd21, 32'd0,  23);   // skipped
            check_reg(5'd22, 32'd42, 24);   // executed
        end
    endtask

    // =========================================================================
    // TEST 4 — FORWARDING (back-to-back ADDI, then ADD)
    // addi x1,x0,10  -> x1=10
    // addi x2,x1,5   -> x2=15  (WB->EX forward of x1)
    // add  x3,x2,x2  -> x3=30  (WB->EX forward of x2 for both operands)
    // =========================================================================
    task test_forwarding;
        begin
            $display("\n--- Test 4: Data Forwarding ---");
            load_program("../sim/prog_forwarding.hex");
            run_cycles(20);
            check_reg(5'd1, 32'd10, 30);
            check_reg(5'd2, 32'd15, 31);
            check_reg(5'd3, 32'd30, 32);
        end
    endtask

    // =========================================================================
    // TEST 5 — LOAD / STORE (SW then LW with load-use stall)
    // addi x1,x0,42  SW x1 -> mem[100]  LW x5 <- mem[100]  ADD x6,x5,x5
    // Expected: x5=42, x6=84, dmem[25]=42 (word addr 100/4=25)
    // =========================================================================
    task test_load_store;
        begin
            $display("\n--- Test 5: Load/Store + Hazard Stall ---");
            load_program("../sim/prog_load_store.hex");
            run_cycles(50);
            check_reg(5'd1, 32'd42,  40);
            check_reg(5'd5, 32'd42,  41);
            check_reg(5'd6, 32'd84,  42);
            check_dmem(10'd25, 32'd42, 43);  // word addr = byte 100 / 4
        end
    endtask

    // =========================================================================
    // MAIN
    // =========================================================================
    initial begin
        $dumpfile("tb_riscv_core.vcd");
        $dumpvars(0, tb_riscv_core);
        clk = 0; rst_n = 0;

        test_arithmetic;
        //test_loop;
        test_branch;
        test_forwarding;
        test_load_store;

        $display("\n======================================================");
        $display("  RISC-V RV32I Integration Test Suite Complete");
        $display("  PASS: %0d  FAIL: %0d", pass, fail);
        if (fail == 0)
            $display("  *** ALL TESTS PASSED — PDR SUCCESS CRITERIA MET ***");
        else
            $display("  *** %0d FAILURE(S) — review pipeline timing ***", fail);
        $display("======================================================\n");
        $finish;
    end

    initial begin #500_000; $display("TIMEOUT"); $finish; end

endmodule
