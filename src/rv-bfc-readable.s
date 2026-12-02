# Brainfuck -> RV32I compiler, bare metal, QEMU "virt"

.equ UART,       0x10000000
.equ UART_LSR,   5          # line status register
.equ RX_READY,   0x01
.equ TX_EMPTY,   0x20
.equ POWEROFF,   0x00100000
.equ TAPE,       0x80010000
.equ TAPE_END,   0x80018000
.equ CODE,       0x80020000
.equ CODE_END,   0x800a0000
.equ STACK_TOP,  0x80100000
.equ SOURCE,     0x80200000
.equ JR_S4,      0x000a0067 # encoding of "jr s4"

# Registers
#   s0 tape pointer    s1 UART base
#   s2 put_char        s3 get_char
#   s4 halt            s5 output pointer
#   s6 output limit    s7 empty stack
#   s8 source pointer
.globl _start
.text
_start:
    li   s1, UART
    la   s2, put_char
    la   s3, get_char
    la   s4, halt
    li   sp, STACK_TOP
    mv   s7, sp
    li   s5, CODE
    li   s6, CODE_END
    li   s8, SOURCE

    li   t0, TAPE
    li   t1, TAPE_END
clear_tape:
    sb   zero, 0(t0)
    addi t0, t0, 1
    bltu t0, t1, clear_tape

compile_next:
    lbu  a2, 0(s8)        # a2 = current character
    addi s8, s8, 1
    beqz a2, finish

    la   t0, table
    la   a1, templates
search:
    lbu  t1, 0(t0)        # command
    beqz t1, compile_next # not a command: skip
    lbu  t2, 1(t0)        # template size
    addi t0, t0, 2
    mv   a0, a1           # a0 = template start
    add  a1, a1, t2       # a1 = template end
    bne  t1, a2, search

    add  t0, s5, t2
    bgtu t0, s6, error_full
copy:
    lw   t1, 0(a0)
    sw   t1, 0(s5)
    addi a0, a0, 4
    addi s5, s5, 4
    bltu a0, a1, copy

    li   t0, '['
    beq  a2, t0, open_loop
    li   t0, ']'
    beq  a2, t0, close_loop
    j    compile_next

open_loop:
    addi sp, sp, -4
    sw   s5, 0(sp)        # push start of loop body
    j    compile_next

close_loop:
    beq  sp, s7, error_close
    lw   t2, 0(sp)        # pop start of loop body
    addi sp, sp, 4
    sw   s5, -12(t2)      # '[' target: after the loop
    sw   t2, -12(s5)      # ']' target: loop body
    j    compile_next

finish:
    bne  sp, s7, error_open
    li   t0, JR_S4
    sw   t0, 0(s5)
    fence.i               # sync instruction fetch
    li   s0, TAPE
    li   t0, CODE
    jr   t0

error_open:
    li   a0, '['
    j    report
error_close:
    li   a0, ']'
    j    report
error_full:
    li   a0, '!'
report:
    jal  uart_send
halt:
    li   t0, POWEROFF
    li   t1, 0x5555
    sw   t1, 0(t0)
    j    halt

# Runtime
put_char:
    lbu  a0, 0(s0)
uart_send: # sends a0
    lbu  t0, UART_LSR(s1)
    andi t0, t0, TX_EMPTY
    beqz t0, uart_send
    sb   a0, 0(s1)
    ret

get_char:
    lbu  t0, UART_LSR(s1)
    andi t0, t0, RX_READY
    beqz t0, get_char
    lbu  a0, 0(s1)
    li   t0, 4 # Ctrl-D means EOF (0)
    bne  a0, t0, not_eof
    li   a0, 0
not_eof:
    li   t0, '\r'
    bne  a0, t0, store
    li   a0, '\n'
store:
    sb   a0, 0(s0)
    ret

# Templates: copied into the output, never run in place.
# Order must match the table.
.balign 4
templates:
t_plus:
    lbu  t0, 0(s0)
    addi t0, t0, 1
    sb   t0, 0(s0)
t_minus:
    lbu  t0, 0(s0)
    addi t0, t0, -1
    sb   t0, 0(s0)
t_right:
    addi s0, s0, 1
t_left:
    addi s0, s0, -1
t_dot:
    jalr s2
t_comma:
    jalr s3
t_open:
    lbu  t0, 0(s0)
    bnez t0, 2f # enter the loop
    jal  t1, 1f # t1 = address of .word
    .word 0 # patched target
1:  lw   t1, 0(t1)
    jr   t1
2:
t_close:
    lbu  t0, 0(s0)
    beqz t0, 2f # leave the loop
    jal  t1, 1f
    .word 0 # patched target
1:  lw   t1, 0(t1)
    jr   t1
2:
t_end:

table: # command, template size
    .byte '+', t_minus - t_plus
    .byte '-', t_right - t_minus
    .byte '>', t_left  - t_right
    .byte '<', t_dot   - t_left
    .byte '.', t_comma - t_dot
    .byte ',', t_open  - t_comma
    .byte '[', t_close - t_open
    .byte ']', t_end   - t_close
    .byte 0
