; =============================================================================
; AsmOS - VGA Text Mode (80x25, 0xB800) & Mode Switch Driver
; =============================================================================

VGA_TEXT_SEG equ 0xB800

; -----------------------------------------------------------------------------
; vtxt_set_mode03: Restore 80x25 16-color text mode and hide hardware cursor
; -----------------------------------------------------------------------------
vtxt_set_mode03:
    push ax
    mov ax, 0x0003
    int 0x10
    call vtxt_hide_cursor
    pop ax
    ret

; -----------------------------------------------------------------------------
; vtxt_set_vga13: Switch to 320x200 256-color VGA Mode 13h
; -----------------------------------------------------------------------------
vtxt_set_vga13:
    push ax
    mov ax, 0x0013
    int 0x10
    pop ax
    ret

; -----------------------------------------------------------------------------
; vtxt_vsync: Wait for VGA vertical retrace (smooth tear-free animation)
; -----------------------------------------------------------------------------
vtxt_vsync:
    push ax
    push dx
    mov dx, 0x03DA
.wait_end:
    in al, dx
    test al, 0x08
    jnz .wait_end
.wait_start:
    in al, dx
    test al, 0x08
    jz .wait_start
    pop dx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vtxt_hide_cursor / vtxt_show_cursor / vtxt_set_cursor (DH=row, DL=col)
; -----------------------------------------------------------------------------
vtxt_hide_cursor:
    push ax
    push cx
    mov ah, 0x01
    mov cx, 0x2607
    int 0x10
    pop cx
    pop ax
    ret

vtxt_show_cursor:
    push ax
    push cx
    mov ah, 0x01
    mov cx, 0x0607
    int 0x10
    pop cx
    pop ax
    ret

vtxt_set_cursor:
    push ax
    push bx
    mov ah, 0x02
    xor bh, bh
    int 0x10
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vtxt_clear: Clear 80x25 screen with attribute in BL
; -----------------------------------------------------------------------------
vtxt_clear:
    push ax
    push cx
    push di
    push es
    mov ax, VGA_TEXT_SEG
    mov es, ax
    xor di, di
    mov ah, bl
    mov al, ' '
    mov cx, 2000                    ; 80 * 25
    cld
    rep stosw
    pop es
    pop di
    pop cx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vtxt_calc_offset: DH=row (0..24), DL=col (0..79) -> DI = (row*80 + col)*2
; -----------------------------------------------------------------------------
vtxt_calc_offset:
    push ax
    push dx
    mov al, dh
    xor ah, ah
    mov di, ax
    shl di, 6                       ; row * 64
    shl ax, 4                       ; row * 16
    add di, ax                      ; row * 80
    xor dh, dh
    add di, dx                      ; + col
    shl di, 1                       ; * 2 bytes/cell
    pop dx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vtxt_putchar_at: AL=char, BL=attr, DH=row, DL=col
; -----------------------------------------------------------------------------
vtxt_putchar_at:
    push ax
    push di
    push es
    call vtxt_calc_offset
    mov ah, bl
    push ax
    mov ax, VGA_TEXT_SEG
    mov es, ax
    pop ax
    mov [es:di], ax
    pop es
    pop di
    pop ax
    ret

; -----------------------------------------------------------------------------
; vtxt_print_at: DS:SI = null-term string, BL=attr, DH=row, DL=col
; NOTE: Uses caller's DS directly so it works seamlessly from INT 80h apps!
; -----------------------------------------------------------------------------
vtxt_print_at:
    push ax
    push di
    push si
    push es
    call vtxt_calc_offset
    mov ax, VGA_TEXT_SEG
    mov es, ax
    mov ah, bl
    cld
.loop:
    lodsb
    test al, al
    jz .done
    mov [es:di], ax
    add di, 2
    jmp .loop
.done:
    pop es
    pop si
    pop di
    pop ax
    ret

; -----------------------------------------------------------------------------
; vtxt_fill_row: Fill entire row DH with char AL and attr BL
; -----------------------------------------------------------------------------
vtxt_fill_row:
    push ax
    push cx
    push dx
    push di
    push es
    xor dl, dl
    call vtxt_calc_offset
    mov ah, bl
    push ax
    mov ax, VGA_TEXT_SEG
    mov es, ax
    pop ax
    mov cx, 80
    cld
    rep stosw
    pop es
    pop di
    pop dx
    pop cx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vtxt_draw_box: Draw single-line CP437 box with interior cleared
;   DH=top row, DL=left col, CH=height (>=2), CL=width (>=2), BL=attr
; -----------------------------------------------------------------------------
vtxt_draw_box:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es

    ; [bp-2]=ax, [bp-4]=bx, [bp-6]=cx (ch=h, cl=w), [bp-8]=dx (dh=row, dl=col)
    mov ax, VGA_TEXT_SEG
    mov es, ax
    mov ah, bl

    ; --- Top Row ---
    call vtxt_calc_offset
    mov al, 0xDA                    ; ┌
    mov [es:di], ax
    add di, 2
    mov cl, [bp-6]                  ; width
    sub cl, 2
    xor ch, ch
    mov al, 0xC4                    ; ─
.top_mid:
    jcxz .top_right
    mov [es:di], ax
    add di, 2
    loop .top_mid
.top_right:
    mov al, 0xBF                    ; ┐
    mov [es:di], ax

    ; --- Middle Rows ---
    mov cl, [bp-5]                  ; height (CH)
    sub cl, 2
    xor ch, ch
    mov dx, [bp-8]
    inc dh
.mid_rows:
    jcxz .bottom_row
    push cx
    call vtxt_calc_offset
    mov ah, [bp-4]                  ; BL attr
    mov al, 0xB3                    ; │
    mov [es:di], ax
    add di, 2
    mov cl, [bp-6]                  ; width
    sub cl, 2
    xor ch, ch
    mov al, ' '
.mid_fill:
    jcxz .mid_right
    mov [es:di], ax
    add di, 2
    loop .mid_fill
.mid_right:
    mov al, 0xB3                    ; │
    mov [es:di], ax
    inc dh
    pop cx
    loop .mid_rows

    ; --- Bottom Row ---
.bottom_row:
    call vtxt_calc_offset
    mov ah, [bp-4]
    mov al, 0xC0                    ; └
    mov [es:di], ax
    add di, 2
    mov cl, [bp-6]
    sub cl, 2
    xor ch, ch
    mov al, 0xC4                    ; ─
.bot_mid:
    jcxz .bot_right
    mov [es:di], ax
    add di, 2
    loop .bot_mid
.bot_right:
    mov al, 0xD9                    ; ┘
    mov [es:di], ax

    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret

; -----------------------------------------------------------------------------
; vtxt_print_dec_at: Print unsigned 16-bit integer BX at DH=row, DL=col, CL=attr
; -----------------------------------------------------------------------------
vtxt_print_dec_at:
    push ax
    push bx
    push cx
    push dx
    push di
    push es

    call vtxt_calc_offset
    mov ax, VGA_TEXT_SEG
    mov es, ax

    mov ax, bx
    mov bx, 10
    push si
    xor si, si                      ; digit count
.div_loop:
    xor dx, dx
    div bx                          ; AX = quotient, DX = remainder
    push dx
    inc si
    test ax, ax
    jnz .div_loop

    mov ah, cl                      ; attr
.print_loop:
    pop dx
    add dl, '0'
    mov al, dl
    mov [es:di], ax
    add di, 2
    dec si
    jnz .print_loop

    pop si
    pop es
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vtxt_print_hex16_at: Print 16-bit hex BX (4 digits) at DH=row, DL=col, CL=attr
; -----------------------------------------------------------------------------
vtxt_print_hex16_at:
    push ax
    push bx
    push cx
    push dx
    push di
    push es

    call vtxt_calc_offset
    mov ax, VGA_TEXT_SEG
    mov es, ax
    mov ah, cl                      ; attr

    mov cx, 4
.hex_loop:
    rol bx, 4
    mov al, bl
    and al, 0x0F
    add al, '0'
    cmp al, '9'
    jbe .store
    add al, 7
.store:
    mov [es:di], ax
    add di, 2
    loop .hex_loop

    pop es
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vtxt_print_hex8_at: Print 8-bit hex AL (2 digits) at DH=row, DL=col, CL=attr
; -----------------------------------------------------------------------------
vtxt_print_hex8_at:
    push ax
    push bx
    push cx
    push di
    push es

    mov bl, al
    call vtxt_calc_offset
    mov ax, VGA_TEXT_SEG
    mov es, ax
    mov ah, cl

    ; High nibble
    mov al, bl
    shr al, 4
    add al, '0'
    cmp al, '9'
    jbe .hi_ok
    add al, 7
.hi_ok:
    mov [es:di], ax
    add di, 2

    ; Low nibble
    mov al, bl
    and al, 0x0F
    add al, '0'
    cmp al, '9'
    jbe .lo_ok
    add al, 7
.lo_ok:
    mov [es:di], ax

    pop es
    pop di
    pop cx
    pop bx
    pop ax
    ret
