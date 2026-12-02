# rv-bfc
A tiny Brainfuck compiler written in RV32I assembly. It runs bare metal on the QEMU `virt` machine: it reads the program from memory, compiles it to machine code and jumps to it.

## Requirements
- `make`, `qemu-system-riscv32` and `riscv64-unknown-elf-` binutils for the assembly version
- Any C99 compiler for the C version

## Using make
```sh
make                   # build rv-bfc.bin
make run SRC=file.bf   # run a program
make debug SRC=file.bf # run and wait for GDB on port 1234
make size              # binary size in bytes
make dump              # disassembly
make clean             # remove build files
```
To exit QEMU press `Ctrl + C`.

## C version
```sh
cc -std=c99 -O2 bfi.c -o bfi    # or gcc
./bfi file.bf
```
It translates the program into an instruction list and interprets it, without generating machine code.

## Notes
- Errors are a single character: `[` or `]` for an unmatched bracket, `!` if the program is too large.
- Tape bounds are not checked.
- Ctrl-D sends 0 to the `,` command.

[WTFPL v2](LICENSE) License. No warranty.
