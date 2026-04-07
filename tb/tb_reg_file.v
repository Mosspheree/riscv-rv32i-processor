// =============================================================================
// Testbench:   tb_reg_file.v
// Module:      reg_file.v
// Description: Verifies:
//              - x0 always reads as zero
//              - Write then read roundtrip
//              - Write-first (transparent read) within same cycle
//              - Reset clears all registers
// =============================================================================

`timescale 1ns/1ps

module tb_reg_file;

    reg         clk, rst_n;
    reg  [ 4:0] rs1_addr, rs2_addr, rd_addr;
    reg  [31:0] rd_data;
    reg         reg_write;
    wire [31:0] rs1_data, rs2_data;

    integer pass = 0, fail = 0;

    reg_file dut (.*);

    always #5 clk = ~clk;

    task check_rs1;
        input [31:0] expected;
        input integer id;
        begin
            if (rs1_data !== expected) begin
                $display("FAIL [%0d]: rs1_addr=%0d => got %h, expected %h", id, rs1_addr, rs1_data, expected);
                fail = fail + 1;
            end else pass = pass + 1;
        end
    endtask

    task write_reg;
        input [4:0] addr;
        input [31:0] data;
        begin
            rd_addr   = addr;
            rd_data   = data;
            reg_write = 1'b1;
            @(posedge clk); #1;
            reg_write = 1'b0;
        end
    endtask

    initial begin
        $dumpfile("tb_reg_file.vcd");
        $dumpvars(0, tb_reg_file);
        clk = 0; rst_n = 0; reg_write = 0;
        rs1_addr = 0; rs2_addr = 0; rd_addr = 0; rd_data = 0;
        @(posedge clk); #1;
        rst_n = 1;

        // Test: x0 is always zero
        rs1_addr = 5'd0;
        write_reg(5'd0, 32'hDEADBEEF); // Attempt write to x0
        rs1_addr = 5'd0; #1;
        check_rs1(32'h0, 1); // Must still be 0

        // Test: Normal write-read
        write_reg(5'd1, 32'hABCD1234);
        rs1_addr = 5'd1; #1;
        check_rs1(32'hABCD1234, 2);

        write_reg(5'd31, 32'hFFFFFFFF);
        rs1_addr = 5'd31; #1;
        check_rs1(32'hFFFFFFFF, 3);

        // Test: Write-first transparency (read same cycle as write)
        rd_addr = 5'd5; rd_data = 32'h12345678; reg_write = 1'b1;
        rs1_addr = 5'd5;
        #1; // Combinational check before clock edge
        check_rs1(32'h12345678, 4); // Write-first
        @(posedge clk); #1;
        reg_write = 1'b0;

        // Test: Reset
        rst_n = 0;
        @(posedge clk); #1;
        rst_n = 1;
        rs1_addr = 5'd1; #1;
        check_rs1(32'h0, 5); // Should be cleared after reset
        rs1_addr = 5'd31; #1;
        check_rs1(32'h0, 6);

        $display("\n===== reg_file Testbench Complete =====");
        $display("PASS: %0d  FAIL: %0d", pass, fail);
        if (fail == 0) $display("ALL TESTS PASSED");
        $finish;
    end

endmodule
