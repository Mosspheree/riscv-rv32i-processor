# =============================================================================
# sim/Makefile — Icarus Verilog Simulation
# Usage:
#   make           — run all testbenches
#   make tb_alu    — run single testbench
#   make waves     — open all VCD files in GTKWave
#   make clean     — remove compiled binaries and VCD files
#
# Requirements:
#   iverilog (Icarus Verilog) — https://github.com/steveicarus/iverilog
#   vvp                       — bundled with iverilog
#   gtkwave (optional)        — for waveform viewing
# =============================================================================

IVERILOG := iverilog
VVP      := vvp
GTKWAVE  := gtkwave

RTL := ../rtl/alu.v           \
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

TB_SRCS := ../tb/tb_alu.v          \
           ../tb/tb_reg_file.v     \
           ../tb/tb_forward_unit.v \
           ../tb/tb_uart_tx.v      \
           ../tb/tb_riscv_core.v

TESTBENCHES := tb_alu tb_reg_file tb_forward_unit tb_uart_tx tb_riscv_core

.PHONY: all $(TESTBENCHES) waves clean

all: $(TESTBENCHES)
	@echo ""
	@echo "============================================================"
	@echo " All testbenches complete."
	@echo "============================================================"

# Each testbench: compile RTL + TB, then simulate
tb_alu: ../tb/tb_alu.v $(RTL)
	@echo "--- Running $@ ---"
	$(IVERILOG) -g2012 -o $@.vvp ../tb/tb_alu.v $(RTL)
	$(VVP) $@.vvp
	@echo ""

tb_reg_file: ../tb/tb_reg_file.v $(RTL)
	@echo "--- Running $@ ---"
	$(IVERILOG) -g2012 -o $@.vvp ../tb/tb_reg_file.v $(RTL)
	$(VVP) $@.vvp
	@echo ""

tb_forward_unit: ../tb/tb_forward_unit.v $(RTL)
	@echo "--- Running $@ ---"
	$(IVERILOG) -g2012 -o $@.vvp ../tb/tb_forward_unit.v $(RTL)
	$(VVP) $@.vvp
	@echo ""

tb_uart_tx: ../tb/tb_uart_tx.v $(RTL)
	@echo "--- Running $@ ---"
	$(IVERILOG) -g2012 -o $@.vvp ../tb/tb_uart_tx.v $(RTL)
	$(VVP) $@.vvp
	@echo ""

tb_riscv_core: ../tb/tb_riscv_core.v $(RTL)
	@echo "--- Running $@ ---"
	$(IVERILOG) -g2012 -o $@.vvp ../tb/tb_riscv_core.v $(RTL)
	$(VVP) $@.vvp
	@echo ""

waves:
	$(GTKWAVE) *.vcd &

clean:
	rm -f *.vvp *.vcd
