# =============================================================================
# File:    sim/sim_all.tcl
# Tool:    ModelSim / Questa Intel FPGA Edition
# Usage:   cd sim && vsim -do sim_all.tcl
# Description:
#   Compiles all RTL and testbenches, then runs each TB in sequence.
#   Results are printed to the transcript. VCD waveform files are written
#   to sim/ for post-sim analysis in GTKWave or ModelSim Wave viewer.
#
#   Testbenches:
#     1. tb_alu          — 28 ALU operation vectors
#     2. tb_reg_file     — write-first, x0 immunity, reset
#     3. tb_forward_unit — forwarding select logic
#     4. tb_uart_tx      — 8N1 framing verification
#     5. tb_riscv_core   — integration: arith, loop, branch, fwd, load/store
# =============================================================================

# Clean
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work

puts "\n============================================================"
puts " RISC-V RV32I Processor — Full Verification Suite"
puts "============================================================\n"

# ── Compile RTL ──────────────────────────────────────────────────────────────
puts "Compiling RTL..."
vlog -work work -quiet \
    ../rtl/alu.v           \
    ../rtl/reg_file.v      \
    ../rtl/imm_gen.v       \
    ../rtl/control_unit.v  \
    ../rtl/hazard_unit.v   \
    ../rtl/forward_unit.v  \
    ../rtl/instr_mem.v     \
    ../rtl/data_mem.v      \
    ../rtl/uart_tx.v       \
    ../rtl/riscv_core.v    \
    ../rtl/top.v
puts "RTL compile complete."

# ── Compile Testbenches ───────────────────────────────────────────────────────
puts "Compiling testbenches..."
vlog -work work -quiet \
    ../tb/tb_alu.v          \
    ../tb/tb_reg_file.v     \
    ../tb/tb_forward_unit.v \
    ../tb/tb_uart_tx.v      \
    ../tb/tb_riscv_core.v
puts "Testbench compile complete.\n"

# ── Helper proc: run a testbench, print header/footer ────────────────────────
proc run_tb {name} {
    puts "------------------------------------------------------------"
    puts " Running: $name"
    puts "------------------------------------------------------------"
    vsim -c work.$name -do "run -all; quit -f"
    puts ""
}

# ── Run all testbenches ───────────────────────────────────────────────────────
run_tb tb_alu
run_tb tb_reg_file
run_tb tb_forward_unit
run_tb tb_uart_tx
run_tb tb_riscv_core

puts "============================================================"
puts " Simulation Suite Complete."
puts " VCD files written to sim/ — open with GTKWave or ModelSim."
puts "============================================================\n"
