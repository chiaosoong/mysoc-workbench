.section .init
.globl _start
_start:
    la sp, _stack_top

    la a0, __data_load_start
    la a1, __data_start
    la a2, __data_end
data_copy:
    bge a1, a2, data_copy_done
    lw t0, 0(a0)
    sw t0, 0(a1)
    addi a0, a0, 4
    addi a1, a1, 4
    j data_copy
data_copy_done:

    la a0, __bss_start
    la a1, __bss_end
bss_clear:
    bge a0, a1, bss_done
    sw zero, 0(a0)
    addi a0, a0, 4
    j bss_clear
bss_done:

    call main

1:  j 1b
