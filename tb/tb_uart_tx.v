// =============================================================================
// Testbench:   tb_uart_tx.v
// Module:      uart_tx.v
// Description: Verifies UART TX 8N1 framing.
//              - Sends 'H' (0x48) and checks start/data/stop bits
//              - Checks busy flag is asserted during transmission
//              - Verifies back-to-back transmissions work correctly
//
// Timing: BAUD_DIV=4 for fast simulation (not 434)
// =============================================================================

`timescale 1ns/1ps

module tb_uart_tx;

    parameter BAUD_DIV = 4;
    parameter BAUD_PERIOD = (BAUD_DIV + 1) * 20; // ns (clk period = 20ns)

    reg        clk, rst_n;
    reg [31:0] addr, write_data;
    reg        mem_write, mem_read;
    wire[31:0] read_data;
    wire       cs, tx, tx_busy;

    integer pass = 0, fail = 0;

    uart_tx #(.BAUD_DIV(BAUD_DIV)) dut (
        .clk(clk), .rst_n(rst_n),
        .addr(addr), .write_data(write_data),
        .mem_write(mem_write), .mem_read(mem_read),
        .read_data(read_data), .cs(cs),
        .tx(tx), .tx_busy(tx_busy)
    );

    always #10 clk = ~clk;

    // Capture a full 10-bit UART frame
    task capture_frame;
        output [9:0] frame;
        integer i;
        begin
            // Wait for start bit (TX falls)
            @(negedge tx);
            // Sample mid-bit for all 10 bits
            #(BAUD_PERIOD / 2);
            for (i = 0; i < 10; i = i + 1) begin
                frame[i] = tx;
                if (i < 9) #(BAUD_PERIOD);
            end
        end
    endtask

    task send_byte;
        input [7:0] data;
        begin
            addr       = 32'h00010000;
            write_data = {24'b0, data};
            mem_write  = 1'b1;
            @(posedge clk); #1;
            mem_write  = 1'b0;
        end
    endtask

    task check;
        input cond;
        input [63:0] id;
        input [127:0] msg;
        begin
            if (!cond) begin $display("FAIL [%0d]: %s", id, msg); fail=fail+1; end
            else begin pass=pass+1; end
        end
    endtask

    reg [9:0] frame;
    integer   i;

    initial begin
        $dumpfile("tb_uart_tx.vcd");
        $dumpvars(0, tb_uart_tx);
        clk=0; rst_n=0; mem_write=0; mem_read=0;
        addr=0; write_data=0;
        @(posedge clk); #1;
        rst_n = 1;

        // ── Check idle state ──────────────────────────────────────────
        #50;
        check(tx == 1'b1, 1, "TX should idle high");
        check(tx_busy == 1'b0, 2, "TX_BUSY should be low at idle");
        check(cs == 1'b0, 3, "CS should be 0 for non-UART address");

        // ── Address decode ────────────────────────────────────────────
        addr = 32'h00010000;
        #1;
        check(cs == 1'b1, 4, "CS should be 1 for UART base address");

        // ── Send 'H' (0x48 = 8'b01001000) ────────────────────────────
        send_byte(8'h48);
        check(tx_busy == 1'b1, 5, "TX_BUSY should assert after write");

        capture_frame(frame);

        // Frame: [0]=start(0), [1..8]=data LSB-first, [9]=stop(1)
        check(frame[0] == 1'b0,  6, "Start bit must be 0");
        check(frame[9] == 1'b1, 7, "Stop bit must be 1");

        // Data bits (LSB first): 'H' = 0x48 = 8'b0100_1000
        for (i = 0; i < 8; i = i + 1) begin
            if (frame[i+1] !== ((8'h48 >> i) & 1'b1)) begin
                $display("FAIL [%0d]: bit %0d wrong, got %b expected %b",
                         8+i, i, frame[i+1], (8'h48>>i)&1);
                fail = fail + 1;
            end else pass = pass + 1;
        end

        // ── TX_BUSY deasserts after frame ─────────────────────────────
        @(posedge clk); #1;
        check(tx_busy == 1'b0, 17, "TX_BUSY should deassert after frame");
        check(tx == 1'b1, 18, "TX should return to idle high");

        // ── Back-to-back: send 'i' then '!' ───────────────────────────
        send_byte(8'h69);  // 'i'
        capture_frame(frame);
        check(frame[0] == 1'b0 && frame[9] == 1'b1, 19, "Frame framing ok");

        // Verify data for 'i' = 0x69
        begin
            reg [7:0] reconstructed;
            for (i = 0; i < 8; i = i + 1)
                reconstructed[i] = frame[i+1];
            check(reconstructed == 8'h69, 20, "Data byte 'i' correct");
        end

        send_byte(8'h21);  // '!'
        capture_frame(frame);
        begin
            reg [7:0] reconstructed;
            for (i = 0; i < 8; i = i + 1)
                reconstructed[i] = frame[i+1];
            check(reconstructed == 8'h21, 21, "'!' byte correct");
        end

        $display("\n===== UART TX Testbench Complete =====");
        $display("PASS: %0d  FAIL: %0d", pass, fail);
        if (fail == 0) $display("ALL TESTS PASSED");
        $finish;
    end

    // Watchdog
    initial begin #5000000; $display("TIMEOUT"); $finish; end

endmodule
