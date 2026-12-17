; =============================================================================
; AsmOS - VGA Mode 13h (320x200, 256-Color) Graphical Desktop Driver
; Uses direct 0xA000 framebuffer writes, VGA DAC palette ports (0x3C8/0x3C9),
; and the BIOS 8x8 ROM bitmap font at 0xF000:0xFA6E.
; =============================================================================

VGA_GFX_SEG     equ 0xA000
BIOS_FONT_SEG   equ 0xF000
BIOS_FONT_OFF   equ 0xFA6E

; Custom Modern Dark Palette Indices (loaded into DAC 16..31)
PAL_BG          equ 16
PAL_BG_DOT      equ 17
PAL_TOPBAR      equ 18
PAL_CARD        equ 19
PAL_CARD_SEL    equ 20
PAL_BORDER      equ 21
PAL_BORDER_HI   equ 22
PAL_TEXT        equ 23
PAL_MUTED       equ 24
PAL_CYAN        equ 25
PAL_CYAN_DIM    equ 26
PAL_AMBER       equ 27
PAL_GREEN       equ 28
PAL_ROSE        equ 29
PAL_SHADOW      equ 30
PAL_DOCK        equ 31

; -----------------------------------------------------------------------------
; vgfx_init_desktop_mode: Enter VGA Mode 13h and program custom dark palette
; -----------------------------------------------------------------------------
vgfx_init_desktop_mode:
    call vtxt_set_vga13
    call vgfx_init_palette
    ret

; -----------------------------------------------------------------------------
; vgfx_init_palette: Write 16 custom 6-bit RGB colors to VGA DAC indices 16..31
; -----------------------------------------------------------------------------
vgfx_init_palette:
    push ax
    push cx
    push dx
    push si

    mov dx, 0x03C8
    mov al, 16
    out dx, al
    inc dx                          ; 0x03C9 DAC Data port

    mov si, vgfx_palette_data
    mov cx, 16 * 3
    cld
.pal_loop:
    lodsb
    out dx, al
    loop .pal_loop

    pop si
    pop dx
    pop cx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vgfx_clear: Clear entire 320x200 framebuffer with color in AL
; -----------------------------------------------------------------------------
vgfx_clear:
    push ax
    push cx
    push di
    push es

    mov ah, al
    push ax
    mov ax, VGA_GFX_SEG
    mov es, ax
    pop ax
    xor di, di
    mov cx, 32000                   ; 64000 bytes / 2
    cld
    rep stosw

    pop es
    pop di
    pop cx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vgfx_put_pixel: Plot pixel at (BX=x, DX=y) with color AL
; -----------------------------------------------------------------------------
vgfx_put_pixel:
    push ax
    push dx
    push di
    push es

    mov di, dx
    shl di, 8                       ; y * 256
    shl dx, 6                       ; y * 64
    add di, dx                      ; y * 320
    add di, bx                      ; + x
    mov dx, VGA_GFX_SEG
    mov es, dx
    mov [es:di], al

    pop es
    pop di
    pop dx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vgfx_fill_rect: Fill solid rectangle
;   BX = x, DX = y, CX = width, SI = height, AL = color
; -----------------------------------------------------------------------------
vgfx_fill_rect:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es

    mov [vgfx_tmp_col], al
    mov [vgfx_tmp_w], cx

    ; Compute start offset DI = y * 320 + x
    mov di, dx
    shl di, 8
    shl dx, 6
    add di, dx
    add di, bx

    mov ax, VGA_GFX_SEG
    mov es, ax
    mov al, [vgfx_tmp_col]
    cld
.row_loop:
    test si, si
    jz .done
    push di
    mov cx, [vgfx_tmp_w]
    rep stosb
    pop di
    add di, 320
    dec si
    jmp .row_loop
.done:
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vgfx_draw_rect: Draw 1px hollow rectangle border
;   BX = x, DX = y, CX = width, SI = height, AL = color
; -----------------------------------------------------------------------------
vgfx_draw_rect:
    push ax
    push bx
    push cx
    push dx
    push si

    ; Top edge (h = 1)
    push si
    mov si, 1
    call vgfx_fill_rect
    pop si

    ; Bottom edge (y + h - 1, h = 1)
    push dx
    push si
    add dx, si
    dec dx
    mov si, 1
    call vgfx_fill_rect
    pop si
    pop dx

    ; Left edge (w = 1)
    push cx
    mov cx, 1
    call vgfx_fill_rect
    pop cx

    ; Right edge (x + w - 1, w = 1)
    push bx
    push cx
    add bx, cx
    dec bx
    mov cx, 1
    call vgfx_fill_rect
    pop cx
    pop bx

    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vgfx_draw_char: Draw 8x8 ASCII char AL at (BX=x, DX=y), color [vgfx_col]
;   Reads glyph bitmaps directly from BIOS ROM at F000:FA6E.
; -----------------------------------------------------------------------------
vgfx_draw_char:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push ds
    push es

    and ax, 0x007F                  ; 0..127 in BIOS 8x8 table
    shl ax, 3                       ; * 8 bytes/glyph
    mov si, BIOS_FONT_OFF
    add si, ax

    ; Compute framebuffer offset DI = y * 320 + x
    mov di, dx
    shl di, 8
    shl dx, 6
    add di, dx
    add di, bx

    mov ah, [vgfx_col]              ; foreground color before changing DS
    mov dx, VGA_GFX_SEG
    mov es, dx
    mov dx, BIOS_FONT_SEG
    mov ds, dx

    mov cx, 8                       ; 8 rows
.glyph_row:
    lodsb                           ; AL = 8-bit row mask from ROM
    push cx
    push di
    mov cx, 8                       ; 8 pixels per row
.glyph_col:
    shl al, 1
    jnc .skip_px
    mov [es:di], ah
.skip_px:
    inc di
    loop .glyph_col
    pop di
    add di, 320
    pop cx
    loop .glyph_row

    pop es
    pop ds
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vgfx_draw_str: Draw null-terminated string DS:SI at (BX=x, DX=y), color AL
; -----------------------------------------------------------------------------
vgfx_draw_str:
    push ax
    push bx
    push si

    mov [vgfx_col], al
    cld
.str_loop:
    lodsb
    test al, al
    jz .str_done
    call vgfx_draw_char
    add bx, 8
    jmp .str_loop
.str_done:
    pop si
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; vgfx_draw_hex8: Draw 2-digit hex/BCD byte AL at (BX=x, DX=y), color CL
; -----------------------------------------------------------------------------
vgfx_draw_hex8:
    push ax
    push bx
    mov [vgfx_col], cl
    push ax
    shr al, 4
    add al, '0'
    cmp al, '9'
    jbe .hi_ok
    add al, 7
.hi_ok:
    call vgfx_draw_char
    add bx, 8
    pop ax
    and al, 0x0F
    add al, '0'
    cmp al, '9'
    jbe .lo_ok
    add al, 7
.lo_ok:
    call vgfx_draw_char
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; Driver Data
; -----------------------------------------------------------------------------
vgfx_col:       db PAL_TEXT
vgfx_tmp_col:   db 0
vgfx_tmp_w:     dw 0

; 6-bit RGB VGA DAC values (0..63) for indices 16..31
vgfx_palette_data:
    db  3,  5,  9                   ; 16: PAL_BG         (#0C1424)
    db  6,  9, 16                   ; 17: PAL_BG_DOT     (#182440)
    db  5,  8, 14                   ; 18: PAL_TOPBAR     (#142038)
    db  8, 12, 20                   ; 19: PAL_CARD       (#203050)
    db 11, 20, 34                   ; 20: PAL_CARD_SEL   (#2C5088)
    db 15, 21, 32                   ; 21: PAL_BORDER     (#3C5480)
    db 22, 32, 46                   ; 22: PAL_BORDER_HI  (#5880B8)
    db 58, 60, 63                   ; 23: PAL_TEXT       (#E8F0FC)
    db 33, 39, 48                   ; 24: PAL_MUTED      (#849CC0)
    db 14, 47, 62                   ; 25: PAL_CYAN       (#38BCF8)
    db  6, 20, 30                   ; 26: PAL_CYAN_DIM   (#185078)
    db 61, 40,  5                   ; 27: PAL_AMBER      (#F4A014)
    db  9, 50, 24                   ; 28: PAL_GREEN      (#24C860)
    db 61, 16, 24                   ; 29: PAL_ROSE       (#F44060)
    db  1,  2,  5                   ; 30: PAL_SHADOW     (#040814)
    db  6,  9, 16                   ; 31: PAL_DOCK       (#182440)
