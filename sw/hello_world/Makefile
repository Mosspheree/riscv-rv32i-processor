# =============================================================================
# Makefile — RISC-V Hello World
# Toolchain: riscv32-unknown-elf-gcc (RISC-V GNU Toolchain)
#
# Targets:
#   make          — build hello_world.elf + hello_world.hex
#   make hex      — convert ELF to $readmemh-compatible hex for Quartus
#   make disasm   — show disassembly (useful for debugging)
#   make clean    — remove build artifacts
#
# Install toolchain (Ubuntu):
#   sudo apt install gcc-riscv64-unknown-elf
#   (use riscv64-unknown-elf-gcc with -march=rv32i -mabi=ilp32)
#
# Or build from source:
#   https://github.com/riscv-collab/riscv-gnu-toolchain
# =============================================================================

CROSS   := riscv32-unknown-elf
# Fallback: some distros ship 64-bit toolchain with 32-bit multilib
# CROSS := riscv64-unknown-elf

CC      := $(CROSS)-gcc
OBJCOPY := $(CROSS)-objcopy
OBJDUMP := $(CROSS)-objdump
PYTHON  := python3

ARCH    := -march=rv32i -mabi=ilp32
CFLAGS  := $(ARCH) -O2 -Wall -ffreestanding -nostdlib -nostartfiles
LDFLAGS := $(ARCH) -T ../common/linker.ld -nostdlib

SRC_DIR := ../common
SRCS    := $(SRC_DIR)/crt0.S $(SRC_DIR)/syscalls.c main.c
TARGET  := hello_world

.PHONY: all hex disasm clean clean-all

all: $(TARGET).elf $(TARGET).hex

$(TARGET).elf: $(SRCS)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^
	@echo "Built $@ — size:"
	@$(CROSS)-size $@

# Convert ELF to Verilog hex format ($readmemh compatible, one word per line)
$(TARGET).hex: $(TARGET).elf
	$(OBJCOPY) -O verilog --verilog-data-width=4 $< $@_raw
	$(PYTHON) ../../tools/elf2hex.py $@_raw $@
	@echo "Hex written to $@ — copy to rtl/instr_mem.hex for Quartus"
	@cp $@ ../../rtl/instr_mem.hex
	@echo "Auto-copied to rtl/instr_mem.hex"

hex: $(TARGET).hex

disasm: $(TARGET).elf
	$(OBJDUMP) -d -M numeric $<

clean:
	rm -f $(TARGET).elf $(TARGET).hex $(TARGET).hex_raw

# Also removes the copy in rtl/ (useful before committing)
clean-all: clean
	rm -f ../../rtl/instr_mem.hex
