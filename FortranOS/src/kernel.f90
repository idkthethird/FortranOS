module kernel
    use, intrinsic :: iso_c_binding
    implicit none

    private
    public :: kmain

    ! VGA Text Mode Memory & Dimensions (80 * 25 = 2000 cells)
    integer(c_intptr_t), parameter :: VGA_ADDR   = int(z'B8000', c_intptr_t)
    integer(c_int), parameter      :: VGA_WIDTH  = 80
    integer(c_int), parameter      :: VGA_HEIGHT = 25
    integer(c_int), parameter      :: VGA_CELLS  = VGA_WIDTH * VGA_HEIGHT

    ! Standard 16 VGA Colors
    integer(c_int16_t), parameter :: VGA_BLACK         = 0
    integer(c_int16_t), parameter :: VGA_BLUE          = 1
    integer(c_int16_t), parameter :: VGA_GREEN         = 2
    integer(c_int16_t), parameter :: VGA_CYAN          = 3
    integer(c_int16_t), parameter :: VGA_RED           = 4
    integer(c_int16_t), parameter :: VGA_MAGENTA       = 5
    integer(c_int16_t), parameter :: VGA_BROWN         = 6
    integer(c_int16_t), parameter :: VGA_LIGHT_GREY    = 7
    integer(c_int16_t), parameter :: VGA_DARK_GREY     = 8
    integer(c_int16_t), parameter :: VGA_LIGHT_BLUE    = 9
    integer(c_int16_t), parameter :: VGA_LIGHT_GREEN   = 10
    integer(c_int16_t), parameter :: VGA_LIGHT_CYAN    = 11
    integer(c_int16_t), parameter :: VGA_LIGHT_RED     = 12
    integer(c_int16_t), parameter :: VGA_LIGHT_MAGENTA = 13
    integer(c_int16_t), parameter :: VGA_YELLOW        = 14
    integer(c_int16_t), parameter :: VGA_WHITE         = 15

    ! Default Color: White (15) on Black (0) -> 0x0F00
    integer(c_int16_t) :: current_color = int(z'0F00', c_int16_t)

    ! Cursor position (1-based), shared with boot.s
    integer(c_int), bind(C, name="vga_row") :: row = 1
    integer(c_int), bind(C, name="vga_col") :: col = 1

    interface print
        module procedure :: print_str
        module procedure :: print_int
    end interface print

contains

    subroutine kmain() bind(C, name="kmain")
        call print("Welcome to FortranOS")
        do
        end do
    end subroutine kmain

    subroutine set_color(fg, bg)
        integer(c_int16_t), intent(in) :: fg, bg
        current_color = shiftl(ior(shiftl(bg, 4), fg), 8)
    end subroutine set_color

    subroutine map_vga(vga_buf)
        integer(c_int16_t), pointer, intent(out) :: vga_buf(:)
        type(c_ptr) :: ptr
        ptr = transfer(VGA_ADDR, ptr)
        call c_f_pointer(ptr, vga_buf, [VGA_CELLS])
    end subroutine map_vga

    subroutine clear_screen()
        integer(c_int16_t), pointer :: vga_buf(:)
        integer(c_int) :: i
        call map_vga(vga_buf)

        do i = 1, VGA_CELLS
            vga_buf(i) = ior(current_color, int(32, c_int16_t))
        end do
        row = 1
        col = 1
    end subroutine clear_screen

    subroutine scroll()
        integer(c_int16_t), pointer :: vga_buf(:)
        integer(c_int) :: i
        call map_vga(vga_buf)

        do i = 1, VGA_CELLS - VGA_WIDTH
            vga_buf(i) = vga_buf(i + VGA_WIDTH)
        end do
        do i = VGA_CELLS - VGA_WIDTH + 1, VGA_CELLS
            vga_buf(i) = ior(current_color, int(32, c_int16_t))
        end do
        row = VGA_HEIGHT
    end subroutine scroll

    subroutine putchar(ch)
        character(len=1, kind=c_char), intent(in) :: ch
        integer(c_int16_t), pointer :: vga_buf(:)
        integer(c_int) :: code, idx

        code = iachar(ch)

        if (code == 10) then
            col = 1
            row = row + 1
        else if (code == 13) then
            col = 1
        else if (code == 9) then
            col = col + (4 - mod(col - 1, 4))
            if (col > VGA_WIDTH) then
                col = 1
                row = row + 1
            end if
        else
            call map_vga(vga_buf)
            idx = (row - 1) * VGA_WIDTH + col
            vga_buf(idx) = ior(current_color, int(code, c_int16_t))
            col = col + 1
            if (col > VGA_WIDTH) then
                col = 1
                row = row + 1
            end if
        end if

        if (row > VGA_HEIGHT) call scroll()
    end subroutine putchar

    subroutine print_str(str)
        character(len=*, kind=c_char), intent(in) :: str
        integer :: i
        do i = 1, len(str)
            call putchar(str(i:i))
        end do
    end subroutine print_str

    subroutine print_int(val)
        integer(c_int32_t), intent(in) :: val
        character(len=12, kind=c_char) :: buf
        integer(c_int32_t) :: n, rem
        integer :: idx

        if (val == 0) then
            call putchar('0')
            return
        end if

        idx = 12
        n = val

        if (n < 0) then
            call putchar('-')
            rem = -mod(n, 10_c_int32_t)
            buf(idx:idx) = achar(int(rem) + 48)
            idx = idx - 1
            n = -(n / 10_c_int32_t)
        end if

        do while (n > 0)
            rem = mod(n, 10_c_int32_t)
            buf(idx:idx) = achar(int(rem) + 48)
            n = n / 10_c_int32_t
            idx = idx - 1
        end do

        call print_str(buf(idx+1:12))
    end subroutine print_int

    subroutine print_hex(val)
        integer(c_int32_t), intent(in) :: val
        character(len=16), parameter :: HEX_CHARS = "0123456789ABCDEF"
        character(len=8, kind=c_char) :: buf
        integer :: i, nibble

        call print_str("0x")
        do i = 0, 7
            nibble = int(iand(shiftr(val, i * 4), 15_c_int32_t)) + 1
            buf(8 - i : 8 - i) = HEX_CHARS(nibble:nibble)
        end do
        call print_str(buf)
    end subroutine print_hex

end module kernel
