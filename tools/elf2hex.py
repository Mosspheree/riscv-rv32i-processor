#!/usr/bin/env python3
"""
elf2hex.py — Converts objcopy --verilog output to $readmemh-compatible hex.

Usage:
    python3 elf2hex.py input.hex_raw output.hex [--mem-size 1024]

The objcopy -O verilog format uses @address lines followed by byte data.
This tool re-packs the bytes as 32-bit little-endian words, one per line,
suitable for $readmemh in Verilog:

    $readmemh("instr_mem.hex", mem);

Output is padded with NOPs (0x00000013 = ADDI x0,x0,0) to mem_size words.
"""

import sys
import argparse

NOP = 0x00000013  # ADDI x0, x0, 0


def parse_verilog_hex(path):
    """Parse objcopy --verilog-data-width=4 output into {word_addr: word} dict."""
    words = {}
    current_addr = 0  # byte address

    with open(path, 'r') as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            if line.startswith('@'):
                # Address directive (byte address in hex)
                current_addr = int(line[1:], 16)
            else:
                # Data: space-separated hex bytes in little-endian word groups
                tokens = line.split()
                for tok in tokens:
                    if len(tok) == 8:
                        # 4-byte word (--verilog-data-width=4 emits 4-byte chunks)
                        # objcopy writes bytes in file order; word is little-endian
                        b = bytes.fromhex(tok)
                        word = int.from_bytes(b, 'little')
                        word_addr = current_addr // 4
                        words[word_addr] = word
                        current_addr += 4
                    elif len(tok) == 2:
                        # Byte-granular (fallback for --verilog-data-width=1)
                        # Accumulate 4 bytes then pack
                        byte_offset = current_addr % 4
                        word_addr   = current_addr // 4
                        if word_addr not in words:
                            words[word_addr] = 0
                        words[word_addr] |= int(tok, 16) << (byte_offset * 8)
                        current_addr += 1

    return words


def write_readmemh(words, out_path, mem_size):
    max_addr = max(words.keys()) + 1 if words else 0
    size = max(mem_size, max_addr)

    with open(out_path, 'w') as f:
        for i in range(size):
            word = words.get(i, NOP)
            f.write(f'{word:08x}\n')

    print(f"Wrote {size} words ({size * 4} bytes) to {out_path}")
    if max_addr > mem_size:
        print(f"WARNING: Program ({max_addr} words) exceeds mem_size ({mem_size} words)!")


def main():
    parser = argparse.ArgumentParser(description='Convert objcopy verilog hex to readmemh')
    parser.add_argument('input',  help='objcopy --verilog output file')
    parser.add_argument('output', help='readmemh output file')
    parser.add_argument('--mem-size', type=int, default=1024,
                        help='Memory size in 32-bit words (default: 1024 = 4KB)')
    args = parser.parse_args()

    words = parse_verilog_hex(args.input)
    if not words:
        print("WARNING: No instructions found in input file.")

    write_readmemh(words, args.output, args.mem_size)


if __name__ == '__main__':
    main()
