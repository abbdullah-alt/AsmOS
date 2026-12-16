; =============================================================================
; AsmOS - INT 80h Syscall Interface Definitions
; =============================================================================
; Calling convention:
;   AH = syscall number
;   Arguments in registers as documented below
;   All non-return registers are preserved by the kernel syscall handler.
; =============================================================================

%define SYS_CLEAR_SCREEN    0x02    ; BL = color attr
%define SYS_GET_KEY         0x03    ; Out: AL = ASCII, AH = scan code (blocking)
%define SYS_POLL_KEY        0x04    ; Out: AX = 0 if none, else AL = ASCII, AH = scan code
%define SYS_PLAY_TONE       0x05    ; BX = frequency in Hz (20..20000)
%define SYS_STOP_TONE       0x06    ; (no args)
%define SYS_DELAY_TICKS     0x07    ; CX = number of 18.2 Hz BIOS ticks (~55ms each)
%define SYS_RANDOM          0x08    ; Out: AX = 16-bit pseudo-random number
%define SYS_GET_TICKS       0x09    ; Out: AX = low 16 bits of BIOS tick counter
%define SYS_GET_RTC         0x0A    ; Out: CH = hour(BCD), CL = min(BCD), DH = sec(BCD)
%define SYS_PRINT_DEC_AT    0x0B    ; BX = uint16, DH = row, DL = col, CL = attr
%define SYS_PRINT_HEX_AT    0x0C    ; BX = uint16, DH = row, DL = col, CL = attr
%define SYS_DRAW_BOX        0x0D    ; DH = row, DL = col, CH = height, CL = width, BL = attr
%define SYS_PRINT_STR_AT    0x0E    ; DS:SI = null-term string, DH = row, DL = col, BL = attr
%define SYS_PUT_CHAR_AT     0x01    ; AL = char, DH = row, DL = col, BL = attr
%define SYS_SET_VGA13       0x0F    ; Switch to 320x200 256-color VGA Mode 13h
%define SYS_SET_TEXT03      0x10    ; Restore 80x25 16-color Text Mode 03h (cursor hidden)
%define SYS_VSYNC           0x11    ; Wait for VGA vertical retrace

; Common scan codes (AH from INT 16h)
%define KEY_ESC             0x01
%define KEY_ENTER           0x1C
%define KEY_SPACE           0x39
%define KEY_TAB             0x0F
%define KEY_BACKSPACE       0x0E
%define KEY_UP              0x48
%define KEY_DOWN            0x50
%define KEY_LEFT            0x4B
%define KEY_RIGHT           0x4D
%define KEY_PGUP            0x49
%define KEY_PGDN            0x51
%define KEY_F5              0x3F

; VGA Text Color Helpers: (bg << 4) | fg
%define ATTR_BLACK_WHITE    0x07
%define ATTR_BLACK_BRIGHT   0x0F
%define ATTR_BLACK_CYAN     0x0B
%define ATTR_BLACK_GREEN    0x0A
%define ATTR_BLACK_YELLOW   0x0E
%define ATTR_BLACK_RED      0x0C
%define ATTR_BLACK_MAGENTA  0x0D
%define ATTR_BLUE_WHITE     0x1F
%define ATTR_BLUE_YELLOW    0x1E
%define ATTR_BLUE_CYAN      0x1B
%define ATTR_CYAN_BLACK     0x30
%define ATTR_WHITE_BLACK    0x70
