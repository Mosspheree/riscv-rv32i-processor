# RISC-V RV32I 3-Stage Pipelined Processor
### Intel MAX 10 FPGA · Quartus Prime Lite · Verilog HDL

---

## Prerequisites

| Tool | Version | Purpose |
|---|---|---|
| [Icarus Verilog](https://github.com/steveicarus/iverilog) | ≥ 11 | RTL simulation (free) |
| [GTKWave](http://gtkwave.sourceforge.net/) | any | Waveform viewing |
| [Quartus Prime Lite](https://www.intel.com/content/www/us/en/products/details/fpga/development-tools/quartus-prime/resource.html) | 21+ | FPGA synthesis (free edition) |
| [RISC-V GNU Toolchain](https://github.com/riscv-collab/riscv-gnu-toolchain) | any | C cross-compiler |
| Python 3 | ≥ 3.6 | ELF-to-hex conversion script |

**Ubuntu/Debian quick install:**
```bash
# Simulation tools
sudo apt install iverilog gtkwave

# RISC-V cross-compiler (64-bit toolchain with 32-bit multilib)
sudo apt install gcc-riscv64-unknown-elf

# If you need riscv32 specifically, build from source:
# https://github.com/riscv-collab/riscv-gnu-toolchain
```

---

## Project Structure

```
riscv_processor/
├── rtl/                        # Synthesizable Verilog RTL
│   ├── alu.v                   # 32-bit ALU — ADD/SUB/AND/OR/XOR/SLL/SRL/SRA/SLT/SLTU
│   ├── reg_file.v              # 32×32 register file (x0 hardwired 0, write-first)
│   ├── imm_gen.v               # Immediate sign-extension (I/S/B/U/J formats)
│   ├── control_unit.v          # Full RV32I opcode decode → all control signals
│   ├── hazard_unit.v           # Load-use stall + branch/jump flush
│   ├── forward_unit.v          # WB→EX data forwarding (eliminates back-to-back stalls)
│   ├── instr_mem.v             # 4 KB instruction ROM (Quartus BRAM inferred)
│   ├── data_mem.v              # 4 KB data RAM (byte/halfword/word, sign-extended reads)
│   ├── uart_tx.v               # Memory-mapped UART TX (8N1, 115200 baud @ 50 MHz)
│   ├── riscv_core.v            # Top-level 3-stage pipeline with peripheral bus
│   └── top.v                   # DE10-Lite wrapper: clk, reset, LEDs, HEX, UART_TX
│
├── tb/                         # Self-checking testbenches
│   ├── tb_alu.v                # 28 ALU operation vectors
│   ├── tb_reg_file.v           # Write-first, x0 immunity, reset
│   ├── tb_forward_unit.v       # All forwarding select combinations
│   ├── tb_uart_tx.v            # 8N1 frame capture and byte verification
│   └── tb_riscv_core.v         # Integration: 5 programs, 43 assertions
│
├── sim/                        # Simulation support
│   ├── sim_all.tcl             # ModelSim/Questa run-all script
│   ├── prog_arithmetic.hex     # Test 1: ADD/SUB/AND/OR/XOR
│   ├── prog_loop.hex           # Test 2: Counter loop (ADDI + BNE)
│   ├── prog_branch.hex         # Test 3: BEQ taken
│   ├── prog_forwarding.hex     # Test 4: Back-to-back dependent ADDIs
│   ├── prog_load_store.hex     # Test 5: SW + LW with load-use stall
│   └── programs.md             # Assembly source for each program
│
├── sw/                         # Bare-metal C software
│   ├── common/
│   │   ├── crt0.S              # C runtime: stack setup, .data copy, .bss zero, main()
│   │   ├── linker.ld           # Linker script: IMEM @ 0x0, DMEM @ 0x1000
│   │   └── uart.h              # UART driver + printf-lite (header-only)
│   └── hello_world/
│       ├── main.c              # Hello World + Fibonacci — PDR physical validation
│       └── Makefile            # Build to ELF + hex (requires RISC-V GNU Toolchain)
│
├── tools/
│   └── elf2hex.py              # Converts objcopy --verilog output to $readmemh hex
│
└── constraints/
    └── de10_lite.qsf           # Quartus pin assignments + 50 MHz timing constraint
```

---

## Pipeline Architecture

```
 ┌──────────────┐  IF/ID  ┌────────────────────┐  ID/EX  ┌────────────────────────┐
 │   Stage 1    │ ──────► │     Stage 2         │ ──────► │       Stage 3          │
 │    FETCH     │         │  DECODE / REG READ  │         │   EXECUTE / WRITEBACK  │
 │              │         │                     │         │                        │
 │  PC register │         │  control_unit       │         │  ALU + forward muxes   │
 │  instr_mem   │         │  reg_file           │         │  branch comparator     │
 │  PC+4        │         │  imm_gen            │         │  data_mem / periph bus │
 └──────────────┘         │  hazard_unit        │         │  writeback to reg_file │
                          └────────────────────┘         └────────────────────────┘
                                   ▲                              │
                                   └──────── forward_unit ────────┘
                                          (WB → EX forwarding)
```

### Hazard Coverage

| Hazard | Detection | Resolution |
|--------|-----------|------------|
| Load-use RAW | `ex_mem_read && rd matches id_rs1/rs2` | Stall PC + IF/ID, flush ID/EX (1 cycle) |
| Back-to-back ALU RAW | `wb_reg_write && wb_rd matches ex_rs1/rs2` | Forward WB result to ALU operand mux |
| Branch taken | `branch_cond` resolved in EX | Flush IF/ID + ID/EX (1 cycle) |
| JAL / JALR | Jump decoded in ID, resolved in EX | Flush IF/ID + ID/EX (1 cycle) |

---

## Memory Map

| Address Range | Region | Size | Notes |
|---|---|---|---|
| `0x00000000–0x00000FFF` | Instruction Memory | 4 KB | BRAM ROM, Harvard |
| `0x00001000–0x00001FFF` | Data Memory | 4 KB | BRAM RAM, Harvard |
| `0x00010000` | UART_DATA `[W]` | 4 B | Write byte to transmit |
| `0x00010004` | UART_STATUS `[R]` | 4 B | Bit 0 = TX busy |

---

## Supported Instructions (Full RV32I)

| Category | Instructions |
|---|---|
| Arithmetic | `ADD` `ADDI` `SUB` |
| Logical | `AND` `ANDI` `OR` `ORI` `XOR` `XORI` |
| Shift | `SLL` `SLLI` `SRL` `SRLI` `SRA` `SRAI` |
| Compare | `SLT` `SLTI` `SLTU` `SLTIU` |
| Load | `LW` `LH` `LB` `LHU` `LBU` |
| Store | `SW` `SH` `SB` |
| Branch | `BEQ` `BNE` `BLT` `BGE` `BLTU` `BGEU` |
| Jump | `JAL` `JALR` |
| Upper Immediate | `LUI` `AUIPC` |

---

## Quickstart: RTL Simulation

```bash
# ModelSim / Questa — from the sim/ directory:
vsim -do sim_all.tcl
```

Expected transcript:
```
--- Test 1: Arithmetic ---
PASS [T1]: x1 = 5
PASS [T2]: x2 = 10
...
--- Test 5: Load/Store + Hazard Stall ---
PASS [T40]: x1 = 42
PASS [T41]: x5 = 42
PASS [T42]: x6 = 84
PASS [T43]: dmem[25] = 0x0000002a
======================================================
  RISC-V RV32I Integration Test Suite Complete
  PASS: 43  FAIL: 0
  *** ALL TESTS PASSED — PDR SUCCESS CRITERIA MET ***
======================================================
```

---

## Quickstart: Build C Software

```bash
# Requires RISC-V GNU Toolchain
# Install: sudo apt install gcc-riscv64-unknown-elf
#      or: https://github.com/riscv-collab/riscv-gnu-toolchain

cd sw/hello_world
make

# Output:
#   hello_world.elf          — ELF binary
#   hello_world.hex          — $readmemh hex
#   ../../rtl/instr_mem.hex  — auto-copied for Quartus synthesis
```

---

## Quickstart: FPGA Synthesis

1. Open **Quartus Prime Lite**
2. **File → Open Project** → `constraints/de10_lite.qsf`
3. Ensure `rtl/instr_mem.hex` contains your program
4. **Processing → Start Compilation** (`Ctrl+L`)
5. Check **Compilation Report**:
   - Logic Elements: target `< 15%` of MAX 10 (50K LEs)
   - Timing: verify positive slack at 50 MHz in **TimeQuest**
6. **Tools → Programmer** → program the DE10-Lite

### Physical Connections

| Signal | DE10-Lite Pin | Purpose |
|---|---|---|
| `CLOCK_50` | PIN_P11 | 50 MHz system clock |
| `KEY[0]` | PIN_B8 | Active-low reset |
| `LEDR[9:0]` | PIN_A8–B11 | `a0[9:0]` — program return value |
| `HEX0–3` | (see QSF) | `a0[15:0]` — hex display |
| `HEX4–5` | (see QSF) | `PC[7:0]` — current program counter |
| `UART_TX` | **GPIO_0 pin 1** | 115200 8N1 serial output |

### UART Monitoring

```bash
# Linux (plug in USB-Serial adapter to GPIO_0[0] + GND):
screen /dev/ttyUSB0 115200

# Expected output after programming:
# ================================
# RISC-V RV32I Processor -- Hello World!
# Intel MAX 10 FPGA | RV32I 3-Stage Pipeline
# ================================
# Fibonacci sequence:
#   fib[0] = 0
#   fib[1] = 1
#   ...
#   fib[12] = 144
# ================================
# PDR Criteria: PASS
# a0 = 0x00000090
# ================================
```

---

## PDR Success Criteria Checklist

- [ ] **RTL Simulation** — run `sim_all.tcl`, confirm `PASS: 43 FAIL: 0`
- [ ] **Resource Utilization** — confirm `< 15%` LEs in Quartus Compilation Report
- [ ] **Physical Validation** — UART prints "Hello World" + Fibonacci on DE10-Lite

---

## Troubleshooting

**`$readmemh: can't open file "instr_mem.hex"`**
The instruction memory hex file is missing. Either build the C software (`cd sw/hello_world && make`) or use one of the sim hex files:
```bash
cp sim/prog_arithmetic.hex rtl/instr_mem.hex
```

**`undefined reference to '_write'` when building C software**
`syscalls.c` must be in the build. It's already wired into `sw/hello_world/Makefile` — make sure you didn't remove it from `SRCS`.

**Icarus Verilog fails with `unknown module type`**
Compile all RTL files together. The `sim/Makefile` handles this. Running `iverilog tb/tb_alu.v` alone won't work — the RTL modules must be included.

**ModelSim: `vsim -do sim_all.tcl` shows wrong pass count**
Run from inside the `sim/` directory. The TCL script uses relative paths to find testbenches and hex files.

**UART output garbled on DE10-Lite**
Verify the USB-Serial adapter is connected to **GPIO_0 pin 1** (not pin 0 — they're adjacent). Baud rate must be **115200 8N1**, no hardware flow control.

**Quartus: timing fails at 50 MHz after adding logic**
The critical path is typically through the ALU → branch comparator → PC mux. Check TimeQuest for the failing path. Reducing combinational depth in `riscv_core.v` (stage 3) usually fixes it.

---

## Stretch Goals (Post-PDR)

| Goal | Effort | Description |
|---|---|---|
| UART RX | Low | Add `uart_rx.v` for bidirectional serial |
| GPIO peripheral | Low | Memory-mapped switch/LED controller |
| Timer/Counter | Medium | Programmable interrupt-generating timer |
| 4-stage pipeline | Medium | Split EX and MEM into separate stages, add MEM→EX forwarding |
| Interrupt support | High | CSR registers + ECALL/EBREAK + `mtvec` trap vector |
| I-cache | High | Direct-mapped cache to decouple BRAM latency from pipeline |
