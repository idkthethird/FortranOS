clang --target=i686-elf -c ./src/boot.s -o boot.o
flang --target=i686-elf -c ./src/kernel.f90 -o kernel.o -O2
ld.lld -m elf_i386 -T ./src/linker.ld -o myos.bin boot.o kernel.o
cp myos.bin isodir/boot/myos.bin
grub-mkrescue -o myos.iso isodir
qemu-system-i386 -cdrom myos.iso