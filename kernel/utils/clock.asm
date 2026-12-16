; =============================================================================
; AsmOS - Built-in Utility: Large ASCII Digital Clock (BIOS RTC INT 1Ah)
; =============================================================================

util_clock:
    pusha
    mov bl, 0x07
    call vtxt_clear

    mov dh, 3
    mov dl, 10
    mov ch, 17
    mov cl, 60
    mov bl, 0x0B
    call vtxt_draw_box

    mov si, clk_title
    mov dh, 3
    mov dl, 28
    mov bl, 0x0E
    call vtxt_print_at

    mov si, clk_hint
    mov dh, 18
    mov dl, 24
    mov bl, 0x07
    call vtxt_print_at

.loop:
    ; Read BIOS RTC Time: CH=hours(BCD), CL=mins(BCD), DH=secs(BCD)
    mov ah, 0x02
    int 0x1A
    mov [clk_h], ch
    mov [clk_m], cl
    mov [clk_s], dh

    ; Draw HH : MM : SS using 5x5 big digits starting at row 8, col 16
    ; Hours high
    mov al, [clk_h]
    shr al, 4
    mov dl, 16
    call clk_draw_digit
    ; Hours low
    mov al, [clk_h]
    and al, 0x0F
    mov dl, 22
    call clk_draw_digit

    ; Colon 1 (col 28)
    mov dl, 28
    call clk_draw_colon

    ; Mins high
    mov al, [clk_m]
    shr al, 4
    mov dl, 32
    call clk_draw_digit
    ; Mins low
    mov al, [clk_m]
    and al, 0x0F
    mov dl, 38
    call clk_draw_digit

    ; Colon 2 (col 44)
    mov dl, 44
    call clk_draw_colon

    ; Secs high
    mov al, [clk_s]
    shr al, 4
    mov dl, 48
    call clk_draw_digit
    ; Secs low
    mov al, [clk_s]
    and al, 0x0F
    mov dl, 54
    call clk_draw_digit

    ; Also display BIOS RTC Date (INT 1Ah AH=04h: CH=century, CL=year, DH=mon, DL=day)
    mov ah, 0x04
    int 0x1A
    mov [clk_cy], ch
    mov [clk_yr], cl
    mov [clk_mo], dh
    mov [clk_dy], dl

    mov si, clk_date_lbl
    mov dh, 15
    mov dl, 29
    mov bl, 0x0A
    call vtxt_print_at

    mov al, [clk_cy]
    mov dh, 15
    mov dl, 36
    mov cl, 0x0F
    call vtxt_print_hex8_at
    mov al, [clk_yr]
    mov dl, 38
    call vtxt_print_hex8_at
    mov al, '-'
    mov bl, 0x07
    mov dl, 40
    call vtxt_putchar_at
    mov al, [clk_mo]
    mov dl, 41
    call vtxt_print_hex8_at
    mov al, '-'
    mov dl, 43
    call vtxt_putchar_at
    mov al, [clk_dy]
    mov dl, 44
    call vtxt_print_hex8_at

    ; Wait 2 ticks (~110ms) and check for ESC/any key
    mov cx, 2
    call tmr_delay_ticks
    call kbd_poll_key
    test ax, ax
    jz .loop

    popa
    ret

; -----------------------------------------------------------------------------
; clk_draw_digit: Draw 5x5 bitmap digit AL (0..9) at row 8, col DL
; -----------------------------------------------------------------------------
clk_draw_digit:
    push ax
    push bx
    push cx
    push dx
    push si

    xor ah, ah
    mov bl, 5
    mul bl
    mov si, clk_font
    add si, ax                      ; SI -> 5 row bytes for digit

    mov dh, 8
    mov cx, 5
.row_l:
    push cx
    push dx
    mov bh, [si]                    ; 5-bit row mask (bits 4..0)
    mov cx, 5
.col_l:
    mov al, ' '
    mov bl, 0x0B
    test bh, 0x10
    jz .empty
    mov al, 0xDB                    ; Full block █
.empty:
    call vtxt_putchar_at
    shl bh, 1
    inc dl
    loop .col_l
    pop dx
    inc dh
    inc si
    pop cx
    loop .row_l

    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

clk_draw_colon:
    push ax
    push bx
    push dx
    mov bl, 0x0E
    mov al, 0xDB
    mov dh, 9
    call vtxt_putchar_at
    mov dh, 11
    call vtxt_putchar_at
    pop dx
    pop bx
    pop ax
    ret

clk_h: db 0
clk_m: db 0
clk_s: db 0
clk_cy: db 0
clk_yr: db 0
clk_mo: db 0
clk_dy: db 0

clk_title:    db ' [ AsmOS Live RTC Clock ] ', 0
clk_date_lbl: db 'Date: ', 0
clk_hint:     db 'Press any key to return to AsmOS', 0

; 5x5 bitmaps for digits 0..9 (bits 4..0 = left..right)
clk_font:
    db 01110b, 10001b, 10001b, 10001b, 01110b  ; 0
    db 00100b, 01100b, 00100b, 00100b, 01110b  ; 1
    db 11110b, 00001b, 01110b, 10000b, 11111b  ; 2
    db 11110b, 00001b, 01110b, 00001b, 11110b  ; 3
    db 10010b, 10010b, 11111b, 00010b, 00010b  ; 4
    db 11111b, 10000b, 11110b, 00001b, 11110b  ; 5
    db 01111b, 10000b, 11110b, 10001b, 01110b  ; 6
    db 11111b, 00001b, 00010b, 00100b, 01000b  ; 7
    db 01110b, 10001b, 01110b, 10001b, 01110b  ; 8
    db 01110b, 10001b, 01111b, 00001b, 11110b  ; 9
