// =============================================================================
// Testbench:   tb_alu.v
// Module:      alu.v
// Description: Exhaustive self-checking testbench for the ALU.
//              Tests all 11 operations with edge cases including:
//              overflow, sign boundaries, zero, all-ones operands.
// =============================================================================

`timescale 1ns/1ps

module tb_alu;

    reg  [31:0] operand_a;
    reg  [31:0] operand_b;
    reg  [ 3:0] alu_ctrl;
    wire [31:0] result;
    wire        zero;

    integer pass = 0;
    integer fail = 0;

    alu dut (
        .operand_a (operand_a),
        .operand_b (operand_b),
        .alu_ctrl  (alu_ctrl),
        .result    (result),
        .zero      (zero)
    );

    // Helper task
    task check;
        input [31:0] expected;
        input [63:0] test_id;
        begin
            #1;
            if (result !== expected) begin
                $display("FAIL [%0d]: op=%b a=%h b=%h => got %h, expected %h",
                          test_id, alu_ctrl, operand_a, operand_b, result, expected);
                fail = fail + 1;
            end else begin
                pass = pass + 1;
            end
        end
    endtask

    initial begin
        $dumpfile("tb_alu.vcd");
        $dumpvars(0, tb_alu);

        // ── ADD (4'b0000) ─────────────────────────────────────────────
        alu_ctrl = 4'b0000;
        operand_a = 32'd10;    operand_b = 32'd20;    check(32'd30,           1);
        operand_a = 32'hFFFFFFFF; operand_b = 32'd1;  check(32'h00000000,     2); // Overflow wrap
        operand_a = 32'b0;     operand_b = 32'b0;     check(32'b0,            3);
        operand_a = 32'h7FFFFFFF; operand_b = 32'h00000001; check(32'h80000000, 4); // Signed overflow

        // ── SUB (4'b0001) ─────────────────────────────────────────────
        alu_ctrl = 4'b0001;
        operand_a = 32'd30;    operand_b = 32'd10;    check(32'd20,           5);
        operand_a = 32'd0;     operand_b = 32'd1;     check(32'hFFFFFFFF,     6); // Borrow/wrap
        operand_a = 32'd5;     operand_b = 32'd5;     check(32'b0,            7);

        // Check zero flag
        if (zero !== 1'b1) begin $display("FAIL [8]: zero flag not asserted"); fail=fail+1; end
        else pass = pass + 1;

        // ── AND (4'b0010) ─────────────────────────────────────────────
        alu_ctrl = 4'b0010;
        operand_a = 32'hFF00FF00; operand_b = 32'h0F0F0F0F; check(32'h0F000F00, 9);
        operand_a = 32'hFFFFFFFF; operand_b = 32'hFFFFFFFF; check(32'hFFFFFFFF, 10);
        operand_a = 32'hFFFFFFFF; operand_b = 32'h00000000; check(32'h00000000, 11);

        // ── OR (4'b0011) ──────────────────────────────────────────────
        alu_ctrl = 4'b0011;
        operand_a = 32'hFF00FF00; operand_b = 32'h0F0F0F0F; check(32'hFF0FFF0F, 12);
        operand_a = 32'h00000000; operand_b = 32'h00000000; check(32'h00000000, 13);

        // ── XOR (4'b0100) ─────────────────────────────────────────────
        alu_ctrl = 4'b0100;
        operand_a = 32'hFF00FF00; operand_b = 32'hFF00FF00; check(32'h00000000, 14); // XOR self = 0
        operand_a = 32'hAAAAAAAA; operand_b = 32'h55555555; check(32'hFFFFFFFF, 15);

        // ── SLL (4'b0101) ─────────────────────────────────────────────
        alu_ctrl = 4'b0101;
        operand_a = 32'h00000001; operand_b = 32'd4;  check(32'h00000010,     16);
        operand_a = 32'h00000001; operand_b = 32'd31; check(32'h80000000,     17);
        operand_a = 32'hFFFFFFFF; operand_b = 32'd1;  check(32'hFFFFFFFE,     18);

        // ── SRL (4'b0110) ─────────────────────────────────────────────
        alu_ctrl = 4'b0110;
        operand_a = 32'h80000000; operand_b = 32'd1;  check(32'h40000000,     19); // Logical: no sign-fill
        operand_a = 32'hFFFFFFFF; operand_b = 32'd4;  check(32'h0FFFFFFF,     20);

        // ── SRA (4'b0111) ─────────────────────────────────────────────
        alu_ctrl = 4'b0111;
        operand_a = 32'h80000000; operand_b = 32'd1;  check(32'hC0000000,     21); // Arithmetic: sign-fill
        operand_a = 32'h7FFFFFFF; operand_b = 32'd4;  check(32'h07FFFFFF,     22);

        // ── SLT (4'b1000) ─────────────────────────────────────────────
        alu_ctrl = 4'b1000;
        operand_a = 32'hFFFFFFFF; operand_b = 32'd0;  check(32'h00000001,     23); // -1 < 0
        operand_a = 32'd1;        operand_b = 32'd0;  check(32'h00000000,     24); //  1 not < 0
        operand_a = 32'd5;        operand_b = 32'd5;  check(32'h00000000,     25); //  equal

        // ── SLTU (4'b1001) ────────────────────────────────────────────
        alu_ctrl = 4'b1001;
        operand_a = 32'hFFFFFFFF; operand_b = 32'd0;  check(32'h00000000,     26); // Large > 0
        operand_a = 32'd0;        operand_b = 32'hFFFFFFFF; check(32'h00000001, 27);

        // ── PASS / LUI (4'b1010) ──────────────────────────────────────
        alu_ctrl = 4'b1010;
        operand_a = 32'hDEADBEEF; operand_b = 32'hABCD1234;
        check(32'hABCD1234, 28); // Must output operand_b

        // Summary
        $display("\n===== ALU Testbench Complete =====");
        $display("PASS: %0d  FAIL: %0d", pass, fail);
        if (fail == 0) $display("ALL TESTS PASSED");
        else           $display("FAILURES DETECTED — review above");
        $finish;
    end

endmodule
