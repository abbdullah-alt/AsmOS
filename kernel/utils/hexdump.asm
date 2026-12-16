; =============================================================================
; AsmOS - Built-in Utility: Interactive Hex Memory Inspector (hexdump)
; =============================================================================
; Inspect live RAM at any Segment:Offset in Hex + ASCII.
; Controls: Up/Down (+/-16B), PgUp/PgDn (+/-256B),
;           1=IVT(0000:0000), 2=Boot(0000:7C00), 3=Kernel(1000:0000),
;           4=AppSlot(2000:0000), 5=BIOS(F000:FF00), ESC=Exit
; =============================================================================

util_hexdump:
    pusha
    mov word [hd_seg], 0x0000
    mov word [hd_off], 0x7C00       ; Start at Bootloader in RAM!

.redraw:
    mov bl, 0x07
    call vtxt_clear

    ; Top Header Bar
    mov dh, 0
    mov al, ' '
    mov bl, 0x1F
    call vtxt_fill_row
    mov si, hd_title
    mov dh, 0
    mov dl, 2
    mov bl, 0x1E
    call vtxt_print_at

    ; Display current SEG:OFF in header
    mov bx, [hd_seg]
    mov dh, 0
    mov dl, 66
    mov cl, 0x1F
    call vtxt_print_hex16_at
    mov al, ':'
    mov bl, 0x1F
    mov dl, 70
    call vtxt_putchar_at
    mov bx, [hd_off]
    mov dl, 71
    mov cl, 0x1F
    call vtxt_print_hex16_at

    ; Column headers
    mov si, hd_cols
    mov dh, 2
    mov dl, 1
    mov bl, 0x0B
    call vtxt_print_at

    ; Dump 18 rows x 16 bytes = 288 bytes
    mov si, [hd_off]
    mov dh, 4
    mov cx, 18

.row_loop:
    push cx
    push si

    ; Print SEG:OFF
    mov bx, [hd_seg]
    mov dl, 1
    mov cl, 0x0E
    call vtxt_print_hex16_at
    mov al, ':'
    mov bl, 0x08
    mov dl, 5
    call vtxt_putchar_at
    mov bx, si
    mov dl, 6
    mov cl, 0x0E
    call vtxt_print_hex16_at

    ; Print 16 hex bytes + 16 ASCII chars
    push es
    mov ax, [hd_seg]
    mov es, ax

    xor bp, bp                      ; byte index 0..15
.byte_loop:
    mov al, [es:si]
    push ax

    ; Hex col = 12 + bp*3
    mov ax, bp
    mov bl, 3
    mul bl
    add al, 12
    mov dl, al
    pop ax
    push ax
    mov cl, 0x07
    test al, al
    jnz .nonzero
    mov cl, 0x08                    ; Dim zero bytes for readability
.nonzero:
    call vtxt_print_hex8_at

    ; ASCII col = 62 + bp
    pop ax
    cmp al, 32
    jb .dot
    cmp al, 126
    ja .dot
    jmp .put_asc
.dot:
    mov al, '.'
.put_asc:
    mov bx, bp
    add bl, 62
    mov dl, bl
    mov bl, 0x0A
    call vtxt_putchar_at

    inc si
    inc bp
    cmp bp, 16
    jb .byte_loop

    pop es
    pop si
    add si, 16
    inc dh
    pop cx
    loop .row_loop

    ; Bottom help bar
    mov dh, 24
    mov al, ' '
    mov bl, 0x70
    call vtxt_fill_row
    mov si, hd_help
    mov dh, 24
    mov dl, 1
    mov bl, 0x70
    call vtxt_print_at

.wait_key:
    call kbd_wait_key
    cmp ah, KEY_ESC
    je .exit
    cmp ah, KEY_UP
    je .scroll_up
    cmp ah, KEY_DOWN
    je .scroll_down
    cmp ah, KEY_PGUP
    je .page_up
    cmp ah, KEY_PGDN
    je .page_down
    cmp al, '1'
    je .jmp_ivt
    cmp al, '2'
    je .jmp_boot
    cmp al, '3'
    je .jmp_kern
    cmp al, '4'
    je .jmp_app
    cmp al, '5'
    je .jmp_bios
    jmp .wait_key

.scroll_up:
    sub word [hd_off], 16
    jmp .redraw
.scroll_down:
    add word [hd_off], 16
    jmp .redraw
.page_up:
    sub word [hd_off], 256
    jmp .redraw
.page_down:
    add word [hd_off], 256
    jmp .redraw
.jmp_ivt:
    mov word [hd_seg], 0x0000
    mov word [hd_off], 0x0000
    jmp .redraw
.jmp_boot:
    mov word [hd_seg], 0x0000
    mov word [hd_off], 0x7C00
    jmp .redraw
.jmp_kern:
    mov word [hd_seg], 0x1000
    mov word [hd_off], 0x0000
    jmp .redraw
.jmp_app:
    mov word [hd_seg], 0x2000
    mov word [hd_off], 0x0000
    jmp .redraw
.jmp_bios:
    mov word [hd_seg], 0xF000
    mov word [hd_off], 0xFF00
    jmp .redraw

.exit:
    popa
    ret

hd_seg:   dw 0
hd_off:   dw 0
hd_title: db 'AsmOS Live Hex Memory Inspector                                 Addr:', 0
hd_cols:  db 'ADDR       00 01 02 03 04 05 06 07 08 09 0A 0B 0C 0D 0E 0F   ASCII', 0
hd_help:  db '[Up/Dn/PgUp/PgDn] Scroll | [1]IVT [2]Boot [3]Kernel [4]App [5]BIOS | [ESC]Exit', 0
