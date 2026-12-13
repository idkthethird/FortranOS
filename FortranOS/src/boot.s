.set ALIGN,    1<<0             # Align loaded modules on page boundaries
.set MEMINFO,  1<<1             # Provide memory map
.set FLAGS,    ALIGN | MEMINFO  # Multiboot 'flag' field
.set MAGIC,    0x1BADB002       # Magic number lets GRUB find the header
.set CHECKSUM, -(MAGIC + FLAGS) # Checksum proves we are multiboot

.set VGA_MEM,    0xB8000
.set VGA_WIDTH,  80
.set VGA_HEIGHT, 25
.set VGA_COLOR,  0x0F           # White on black

# Shared 1-based cursor variables defined in kernel.f90
.extern vga_row
.extern vga_col

.section .multiboot
.align 4
.long MAGIC
.long FLAGS
.long CHECKSUM

.section .data
boot_msg:
    .asciz "[BOOT] 32-bit Multiboot kernel initialized...\n"

.section .bss
.align 16
stack_bottom:
    .skip 16384                 # 16 KiB stack
stack_top:

.section .text
.global _start
.type _start, @function
_start:
    mov $stack_top, %esp        # Set up the stack pointer

    call clear_screen

    mov $boot_msg, %esi
    call print_str

    call kmain                  # Jump to Fortran kernel

    cli                         # Halt if kmain ever returns
1:  hlt
    jmp 1b

# Clears the 80x25 VGA text screen and resets vga_row/vga_col to 1
.global clear_screen
.type clear_screen, @function
clear_screen:
    push %eax
    push %ecx
    push %edi

    mov $VGA_MEM, %edi
    mov $VGA_COLOR, %ah
    mov $' ', %al
    mov $(VGA_WIDTH * VGA_HEIGHT), %ecx
    rep stosw

    movl $1, vga_row
    movl $1, vga_col

    pop %edi
    pop %ecx
    pop %eax
    ret

# Prints a null-terminated string pointed to by %esi and updates vga_row/vga_col
.global print_str
.type print_str, @function
print_str:
    push %eax
    push %ebx
    push %ecx
    push %edx
    push %edi
    push %esi

    # Convert 1-based (vga_row, vga_col) to byte offset
    mov vga_row, %eax
    dec %eax
    imul $VGA_WIDTH, %eax
    mov vga_col, %ebx
    dec %ebx
    add %ebx, %eax
    shl $1, %eax
    mov %eax, %edi

.Lloop:
    lodsb
    test %al, %al
    jz .Ldone

    cmp $10, %al                # '\n'
    je .Lnewline

    mov $VGA_COLOR, %ah
    mov %ax, VGA_MEM(%edi)
    add $2, %edi
    jmp .Lcheck_scroll

.Lnewline:
    mov %edi, %eax
    xor %edx, %edx
    mov $(VGA_WIDTH * 2), %ebx
    div %ebx
    inc %eax
    mul %ebx
    mov %eax, %edi

.Lcheck_scroll:
    cmp $(VGA_WIDTH * VGA_HEIGHT * 2), %edi
    jl .Lloop

    # Scroll up 1 row
    push %esi
    mov $(VGA_MEM + VGA_WIDTH * 2), %esi
    mov $VGA_MEM, %edi
    mov $(VGA_WIDTH * (VGA_HEIGHT - 1)), %ecx
    rep movsw

    mov $VGA_COLOR, %ah
    mov $' ', %al
    mov $VGA_WIDTH, %ecx
    rep stosw
    pop %esi

    mov $((VGA_HEIGHT - 1) * VGA_WIDTH * 2), %edi
    jmp .Lloop

.Ldone:
    # Write updated 1-based position back to vga_row and vga_col
    shr $1, %edi
    mov %edi, %eax
    xor %edx, %edx
    mov $VGA_WIDTH, %ebx
    div %ebx
    inc %eax
    inc %edx
    mov %eax, vga_row
    mov %edx, vga_col

    pop %esi
    pop %edi
    pop %edx
    pop %ecx
    pop %ebx
    pop %eax
    ret
