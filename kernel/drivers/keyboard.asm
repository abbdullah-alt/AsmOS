; =============================================================================
; AsmOS - Keyboard Driver (BIOS INT 16h)
; =============================================================================

; -----------------------------------------------------------------------------
; kbd_wait_key: Blocking wait for key press
; Out: AL = ASCII char, AH = scan code
; -----------------------------------------------------------------------------
kbd_wait_key:
    xor ah, ah
    int 0x16
    ret

; -----------------------------------------------------------------------------
; kbd_poll_key: Non-blocking key check
; Out: AX = 0 if no key available, else AL = ASCII, AH = scan code (consumed)
; -----------------------------------------------------------------------------
kbd_poll_key:
    mov ah, 0x01
    int 0x16
    jz .no_key
    xor ah, ah
    int 0x16
    ret
.no_key:
    xor ax, ax
    ret

; -----------------------------------------------------------------------------
; kbd_read_line: Interactive line input with visual echo & backspace
; In:  ES:DI (or DS:DI) = buffer, CX = max chars (excluding null),
;      DH = row, DL = start col, BL = attr
; Out: CX = actual length typed, buffer null-terminated
;      AL = 0x1C (Enter) or 0x09 (Tab pressed on empty/any line to toggle TUI)
; -----------------------------------------------------------------------------
kbd_read_line:
    push bx
    push dx
    push si
    push di

    mov si, di                      ; SI = buffer start
    xor bp, bp                      ; BP = current length
    mov [kbd_max_len], cx

    call vtxt_show_cursor
    call vtxt_set_cursor

.read_loop:
    call kbd_wait_key

    ; Tab key -> switch to TUI launcher
    cmp ah, KEY_TAB
    je .tab_exit

    ; Enter key -> finish
    cmp al, 13
    je .done_enter

    ; Backspace
    cmp al, 8
    je .backspace

    ; Printable ASCII (32..126)
    cmp al, 32
    jb .read_loop
    cmp al, 126
    ja .read_loop

    cmp bp, [kbd_max_len]
    jae .read_loop

    mov [ds:si + bp], al
    inc bp
    call vtxt_putchar_at
    inc dl
    call vtxt_set_cursor
    jmp .read_loop

.backspace:
    test bp, bp
    jz .read_loop
    dec bp
    dec dl
    mov al, ' '
    call vtxt_putchar_at
    call vtxt_set_cursor
    jmp .read_loop

.tab_exit:
    mov byte [ds:si + bp], 0
    mov cx, bp
    mov al, 0x09
    call vtxt_hide_cursor
    pop di
    pop si
    pop dx
    pop bx
    ret

.done_enter:
    mov byte [ds:si + bp], 0
    mov cx, bp
    mov al, 13
    call vtxt_hide_cursor
    pop di
    pop si
    pop dx
    pop bx
    ret

kbd_max_len: dw 0
