// =============================================================================
// Module:      riscv_core.v  (v2 — with forwarding + peripheral bus)
// Project:     RISC-V RV32I 3-Stage Pipelined Processor
// Description: Top-level pipeline integration.
//
//  Pipeline: IF | ID | EX/WB
//  New in v2:
//    - forward_unit wired to ALU operand muxes (eliminates back-to-back stalls)
//    - Peripheral bus port: addresses >= 0x00010000 bypass data_mem
//    - Branch comparator uses forwarded RS1/RS2 (was using pre-forwarded values)
// =============================================================================

`timescale 1ns/1ps

module riscv_core (
    input  wire        clk,
    input  wire        rst_n,

    // External peripheral bus
    output wire [31:0] periph_addr,
    output wire [31:0] periph_wdata,
    output wire        periph_we,
    output wire        periph_re,
    output wire [ 2:0] periph_size,
    input  wire [31:0] periph_rdata,

    // Diagnostic outputs
    output wire [31:0] dbg_pc,
    output wire [31:0] dbg_instr,
    output wire [31:0] dbg_alu_result,
    output wire [31:0] dbg_reg_x10
);

    // =========================================================================
    // STAGE 1 — FETCH
    // =========================================================================
    reg  [31:0] pc_reg;
    wire [31:0] pc_plus4        = pc_reg + 32'd4;
    wire        pc_stall;
    wire        branch_taken_wire;
    wire        ex_jump_wire;
    // branch_target declared after ex_pc/ex_imm regs
    wire [31:0] branch_target;

    always @(posedge clk or negedge rst_n)
        if (!rst_n) pc_reg <= 32'b0;
        else        pc_reg <= (branch_taken_wire || ex_jump_wire) ? branch_target :
                               pc_stall                           ? pc_reg        :
                               pc_plus4;

    wire [31:0] if_instruction;
    instr_mem u_instr_mem (.clk(clk), .pc(pc_reg), .instruction(if_instruction));

    // IF/ID register
    wire if_id_stall, if_id_flush;
    reg [31:0] id_pc, id_instruction;
    always @(posedge clk or negedge rst_n)
        if (!rst_n || if_id_flush) begin
            id_pc          <= 32'b0;
            id_instruction <= 32'h00000013;
        end else if (!if_id_stall) begin
            id_pc          <= pc_reg;
            id_instruction <= if_instruction;
        end

    // =========================================================================
    // STAGE 2 — DECODE / REGISTER READ
    // =========================================================================
    wire [ 6:0] id_opcode = id_instruction[ 6: 0];
    wire [ 4:0] id_rd     = id_instruction[11: 7];
    wire [ 2:0] id_funct3 = id_instruction[14:12];
    wire [ 4:0] id_rs1    = id_instruction[19:15];
    wire [ 4:0] id_rs2    = id_instruction[24:20];
    wire [ 6:0] id_funct7 = id_instruction[31:25];

    wire [3:0] id_alu_ctrl;
    wire [2:0] id_imm_sel, id_mem_size, id_branch_type;
    wire       id_reg_write, id_mem_read, id_mem_write;
    wire       id_branch, id_jump, id_jump_reg, id_alu_src, id_pc_src;
    wire       id_wb_sel, id_lui_sel, id_invalid;

    control_unit u_ctrl (
        .opcode(id_opcode), .funct3(id_funct3), .funct7(id_funct7),
        .alu_ctrl(id_alu_ctrl), .imm_sel(id_imm_sel),
        .reg_write(id_reg_write), .mem_read(id_mem_read), .mem_write(id_mem_write),
        .mem_size(id_mem_size), .branch(id_branch), .branch_type(id_branch_type),
        .jump(id_jump), .jump_reg(id_jump_reg), .alu_src(id_alu_src),
        .pc_src(id_pc_src), .wb_sel(id_wb_sel), .lui_sel(id_lui_sel),
        .invalid_instr(id_invalid)
    );

    wire [31:0] id_imm;
    imm_gen u_imm_gen (.instruction(id_instruction), .imm_sel(id_imm_sel), .imm_out(id_imm));

    // Writeback signals declared after EX regs (used here via forward declarations)
    wire [31:0] ex_wb_data;
    wire [ 4:0] ex_rd_out;
    wire        ex_reg_write_out;
    wire [31:0] id_rs1_data, id_rs2_data;

    reg_file u_reg_file (
        .clk(clk), .rst_n(rst_n),
        .rs1_addr(id_rs1), .rs2_addr(id_rs2),
        .rs1_data(id_rs1_data), .rs2_data(id_rs2_data),
        .rd_addr(ex_rd_out), .rd_data(ex_wb_data), .reg_write(ex_reg_write_out)
    );

    // Hazard unit needs EX-stage signals declared below — they're regs so OK
    wire id_ex_flush;
    // ex_mem_read_r, ex_reg_write_r etc. declared in the ID/EX register block

    // ID/EX pipeline register
    reg [31:0] ex_pc, ex_rs1_data, ex_rs2_data, ex_imm;
    reg [ 4:0] ex_rd_r, ex_rs1_r, ex_rs2_r;
    reg [ 3:0] ex_alu_ctrl_r;
    reg        ex_alu_src_r, ex_pc_src_r;
    reg        ex_reg_write_r, ex_mem_read_r, ex_mem_write_r;
    reg [ 2:0] ex_mem_size_r, ex_branch_type_r;
    reg        ex_branch_r, ex_jump_r, ex_jump_reg_r, ex_wb_sel_r, ex_lui_sel_r;

    always @(posedge clk or negedge rst_n)
        if (!rst_n || id_ex_flush) begin
            ex_pc <= 0; ex_rs1_data <= 0; ex_rs2_data <= 0; ex_imm <= 0;
            ex_rd_r <= 0; ex_rs1_r <= 0; ex_rs2_r <= 0;
            ex_alu_ctrl_r <= 0; ex_alu_src_r <= 0; ex_pc_src_r <= 0;
            ex_reg_write_r <= 0; ex_mem_read_r <= 0; ex_mem_write_r <= 0;
            ex_mem_size_r <= 0; ex_branch_r <= 0; ex_branch_type_r <= 0;
            ex_jump_r <= 0; ex_jump_reg_r <= 0; ex_wb_sel_r <= 0; ex_lui_sel_r <= 0;
        end else begin
            ex_pc <= id_pc; ex_rs1_data <= id_rs1_data; ex_rs2_data <= id_rs2_data;
            ex_imm <= id_imm; ex_rd_r <= id_rd; ex_rs1_r <= id_rs1; ex_rs2_r <= id_rs2;
            ex_alu_ctrl_r <= id_alu_ctrl; ex_alu_src_r <= id_alu_src; ex_pc_src_r <= id_pc_src;
            ex_reg_write_r <= id_reg_write; ex_mem_read_r <= id_mem_read;
            ex_mem_write_r <= id_mem_write; ex_mem_size_r <= id_mem_size;
            ex_branch_r <= id_branch; ex_branch_type_r <= id_branch_type;
            ex_jump_r <= id_jump; ex_jump_reg_r <= id_jump_reg;
            ex_wb_sel_r <= id_wb_sel; ex_lui_sel_r <= id_lui_sel;
        end

    // Now wire hazard unit (uses ex_* regs)
    hazard_unit u_hazard (
        .id_rs1(id_rs1), .id_rs2(id_rs2),
        .ex_rd(ex_rd_out), .ex_mem_read(ex_mem_read_r),
        .ex_reg_write(ex_reg_write_r), .ex_branch(ex_branch_r),
        .ex_jump(ex_jump_r), .branch_taken(branch_taken_wire),
        .pc_stall(pc_stall), .if_id_stall(if_id_stall),
        .id_ex_flush(id_ex_flush), .if_id_flush(if_id_flush)
    );

    // =========================================================================
    // STAGE 3 — EXECUTE / WRITEBACK
    // =========================================================================

    // Forwarding unit
    wire [1:0] fwd_a, fwd_b;
    forward_unit u_fwd (
        .ex_rs1(ex_rs1_r), .ex_rs2(ex_rs2_r),
        .wb_rd(ex_rd_out), .wb_reg_write(ex_reg_write_out),
        .fwd_a(fwd_a), .fwd_b(fwd_b)
    );

    wire [31:0] fwd_rs1 = (fwd_a == 2'b01) ? ex_wb_data : ex_rs1_data;
    wire [31:0] fwd_rs2 = (fwd_b == 2'b01) ? ex_wb_data : ex_rs2_data;

    wire [31:0] alu_op_a = ex_pc_src_r  ? ex_pc   : fwd_rs1;
    wire [31:0] alu_op_b = ex_alu_src_r ? ex_imm  : fwd_rs2;

    wire [31:0] alu_result;
    wire        alu_zero;
    alu u_alu (.operand_a(alu_op_a), .operand_b(alu_op_b),
               .alu_ctrl(ex_alu_ctrl_r), .result(alu_result), .zero(alu_zero));

    // Branch target: PC-relative for branches/JAL, RS1-relative for JALR
    assign branch_target = ex_jump_reg_r ? (fwd_rs1 + ex_imm) & ~32'b1
                                         : ex_pc + ex_imm;

    // Branch condition
    reg branch_cond;
    always @(*) case (ex_branch_type_r)
        3'b000: branch_cond = (fwd_rs1 == fwd_rs2);
        3'b001: branch_cond = (fwd_rs1 != fwd_rs2);
        3'b100: branch_cond = ($signed(fwd_rs1) <  $signed(fwd_rs2));
        3'b101: branch_cond = ($signed(fwd_rs1) >= $signed(fwd_rs2));
        3'b110: branch_cond = (fwd_rs1 <  fwd_rs2);
        3'b111: branch_cond = (fwd_rs1 >= fwd_rs2);
        default: branch_cond = 1'b0;
    endcase

    assign branch_taken_wire = ex_branch_r && branch_cond;
    assign ex_jump_wire      = ex_jump_r;

    // Memory / peripheral address decode (peripheral = addr >= 0x00010000)
    wire is_periph = (alu_result[31:16] != 16'b0);

    wire [31:0] mem_read_data;
    data_mem u_data_mem (
        .clk(clk), .addr(alu_result), .write_data(fwd_rs2),
        .mem_read (ex_mem_read_r  && !is_periph),
        .mem_write(ex_mem_write_r && !is_periph),
        .mem_size(ex_mem_size_r), .read_data(mem_read_data)
    );

    assign periph_addr  = alu_result;
    assign periph_wdata = fwd_rs2;
    assign periph_we    = ex_mem_write_r && is_periph;
    assign periph_re    = ex_mem_read_r  && is_periph;
    assign periph_size  = ex_mem_size_r;

    wire [31:0] load_data = is_periph ? periph_rdata : mem_read_data;

    // Writeback
    assign ex_wb_data       = ex_jump_r   ? (ex_pc + 32'd4) :
                              ex_wb_sel_r ? load_data        :
                              alu_result;
    assign ex_rd_out        = ex_rd_r;
    assign ex_reg_write_out = ex_reg_write_r;

    // Diagnostics
    assign dbg_pc         = pc_reg;
    assign dbg_instr      = id_instruction;
    assign dbg_alu_result = alu_result;

    reg_file u_dbg_rf (
        .clk(clk), .rst_n(rst_n),
        .rs1_addr(5'd10), .rs2_addr(5'd0),
        .rs1_data(dbg_reg_x10), .rs2_data(),
        .rd_addr(ex_rd_out), .rd_data(ex_wb_data), .reg_write(ex_reg_write_out)
    );

endmodule
