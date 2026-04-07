// =============================================================================
// Testbench:   tb_forward_unit.v
// Module:      forward_unit.v
// Description: Verifies all forwarding select combinations:
//              - No forward (different registers or no writeback)
//              - Forward A only (RS1 matches WB rd)
//              - Forward B only (RS2 matches WB rd)
//              - Forward both (RS1 and RS2 both match WB rd — rare but valid)
//              - x0 is never forwarded
// =============================================================================

`timescale 1ns/1ps

module tb_forward_unit;

    reg  [ 4:0] ex_rs1, ex_rs2, wb_rd;
    reg         wb_reg_write;
    wire [ 1:0] fwd_a, fwd_b;

    integer pass = 0, fail = 0;

    forward_unit dut (.*);

    task check2;
        input [1:0] got_a, got_b, exp_a, exp_b;
        input integer id;
        begin
            if (got_a !== exp_a || got_b !== exp_b) begin
                $display("FAIL [%0d]: fwd_a=%b fwd_b=%b, expected a=%b b=%b",
                          id, got_a, got_b, exp_a, exp_b);
                fail = fail + 1;
            end else pass = pass + 1;
        end
    endtask

    initial begin
        $dumpfile("tb_forward_unit.vcd");
        $dumpvars(0, tb_forward_unit);

        // No forward — reg_write low
        wb_reg_write=0; wb_rd=5'd3; ex_rs1=5'd3; ex_rs2=5'd3; #1;
        check2(fwd_a, fwd_b, 2'b00, 2'b00, 1);

        // No forward — wb_rd = x0 (never forward x0)
        wb_reg_write=1; wb_rd=5'd0; ex_rs1=5'd0; ex_rs2=5'd0; #1;
        check2(fwd_a, fwd_b, 2'b00, 2'b00, 2);

        // No forward — registers don't match
        wb_reg_write=1; wb_rd=5'd5; ex_rs1=5'd1; ex_rs2=5'd2; #1;
        check2(fwd_a, fwd_b, 2'b00, 2'b00, 3);

        // Forward A only
        wb_reg_write=1; wb_rd=5'd7; ex_rs1=5'd7; ex_rs2=5'd2; #1;
        check2(fwd_a, fwd_b, 2'b01, 2'b00, 4);

        // Forward B only
        wb_reg_write=1; wb_rd=5'd7; ex_rs1=5'd1; ex_rs2=5'd7; #1;
        check2(fwd_a, fwd_b, 2'b00, 2'b01, 5);

        // Forward both A and B (instruction uses same register for both operands)
        wb_reg_write=1; wb_rd=5'd10; ex_rs1=5'd10; ex_rs2=5'd10; #1;
        check2(fwd_a, fwd_b, 2'b01, 2'b01, 6);

        // Forward A — check high register (x31)
        wb_reg_write=1; wb_rd=5'd31; ex_rs1=5'd31; ex_rs2=5'd1; #1;
        check2(fwd_a, fwd_b, 2'b01, 2'b00, 7);

        $display("\n===== forward_unit Testbench Complete =====");
        $display("PASS: %0d  FAIL: %0d", pass, fail);
        if (fail == 0) $display("ALL TESTS PASSED");
        $finish;
    end

endmodule
