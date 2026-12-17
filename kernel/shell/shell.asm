; =============================================================================
; AsmOS - Hybrid Shell: VGA Mode 13h Graphical Desktop + Interactive CLI Shell
; =============================================================================

APP_SEG         equ 0x2000
TUI_ITEM_COUNT  equ 8

; -----------------------------------------------------------------------------
; shell_main: Entry point from kernel. Starts in VGA Graphical Desktop.
; -----------------------------------------------------------------------------
shell_main:
    mov byte [tui_sel], 0
.tui_loop:
    call tui_launcher
    cmp al, 1                       ; 1 = switch to CLI
    je .cli_mode
    jmp .tui_loop
.cli_mode:
    call vtxt_set_mode03
    call cli_shell
    jmp .tui_loop

; =============================================================================
; PART 1: VGA Mode 13h (320x200) Graphical Desktop Launcher
; =============================================================================
tui_launcher:
.full_redraw:
    call vgfx_init_desktop_mode

    ; Clear desktop background
    mov al, PAL_BG
    call vgfx_clear

    ; Subtle 16x16 dot-grid wallpaper (y = 24..152)
    mov dx, 24
.dot_y:
    mov bx, 8
.dot_x:
    mov al, PAL_BG_DOT
    call vgfx_put_pixel
    add bx, 16
    cmp bx, 316
    jb .dot_x
    add dx, 16
    cmp dx, 154
    jb .dot_y

    ; --- Top Taskbar (y = 0..17) ---
    mov bx, 0
    mov dx, 0
    mov cx, 320
    mov si, 17
    mov al, PAL_TOPBAR
    call vgfx_fill_rect
    mov bx, 0
    mov dx, 17
    mov cx, 320
    mov si, 1
    mov al, PAL_BORDER
    call vgfx_fill_rect

    ; Cyan "86" pill badge
    mov bx, 6
    mov dx, 3
    mov cx, 22
    mov si, 11
    mov al, PAL_CYAN_DIM
    call vgfx_fill_rect
    mov al, PAL_CYAN
    call vgfx_draw_rect
    mov si, gfx_badge_86
    mov bx, 9
    mov dx, 5
    mov al, PAL_CYAN
    call vgfx_draw_str

    ; Title in top bar
    mov si, gfx_topbar_title
    mov bx, 34
    mov dx, 5
    mov al, PAL_TEXT
    call vgfx_draw_str

    mov si, gfx_topbar_sub
    mov bx, 82
    mov dx, 5
    mov al, PAL_MUTED
    call vgfx_draw_str

    ; --- Bottom Inspector Dock (y = 156..199) ---
    mov bx, 0
    mov dx, 156
    mov cx, 320
    mov si, 1
    mov al, PAL_BORDER
    call vgfx_fill_rect
    mov bx, 0
    mov dx, 157
    mov cx, 320
    mov si, 43
    mov al, PAL_DOCK
    call vgfx_fill_rect

    ; Shortcut hint bar at bottom of dock
    mov si, gfx_footer_hint
    mov bx, 8
    mov dx, 187
    mov al, PAL_CYAN
    call vgfx_draw_str

.draw_items:
    call vtxt_vsync
    xor bx, bx
.tile_loop:
    push bx
    call gfx_draw_tile
    pop bx
    inc bx
    cmp bx, TUI_ITEM_COUNT
    jb .tile_loop

    call gfx_draw_inspector

.poll_loop:
    call gfx_draw_clock

    mov cx, 1
    call tmr_delay_ticks
    call kbd_poll_key
    test ax, ax
    jz .poll_loop

    cmp ah, KEY_LEFT
    je .move_left
    cmp ah, KEY_RIGHT
    je .move_right
    cmp ah, KEY_UP
    je .move_vert
    cmp ah, KEY_DOWN
    je .move_vert
    cmp ah, KEY_TAB
    je .to_cli
    cmp al, 13
    je .launch
    cmp al, 'r'
    je .do_reboot
    cmp al, 'R'
    je .do_reboot
    jmp .poll_loop

.move_left:
    cmp byte [tui_sel], 0
    je .wrap_end
    dec byte [tui_sel]
    jmp .draw_items
.wrap_end:
    mov byte [tui_sel], TUI_ITEM_COUNT - 1
    jmp .draw_items

.move_right:
    inc byte [tui_sel]
    cmp byte [tui_sel], TUI_ITEM_COUNT
    jb .draw_items
    mov byte [tui_sel], 0
    jmp .draw_items

.move_vert:
    xor byte [tui_sel], 4           ; Toggle between top row (0..3) and bottom row (4..7)
    jmp .draw_items

.to_cli:
    mov al, 1
    ret

.do_reboot:
    jmp os_reboot

.launch:
    call vtxt_set_mode03            ; Clean text mode baseline before launching app/util
    xor bh, bh
    mov bl, [tui_sel]
    call run_item_by_index
    jmp .full_redraw

; -----------------------------------------------------------------------------
; gfx_draw_tile: Draw desktop app tile for index BL (0..7)
; -----------------------------------------------------------------------------
gfx_draw_tile:
    pusha

    mov [tile_idx], bl

    ; Compute column (BL & 3) and row (BL >> 2)
    mov al, bl
    and al, 3
    mov ah, 77
    mul ah
    add ax, 9
    mov [tile_x], ax

    mov al, [tile_idx]
    shr al, 2
    mov ah, 64
    mul ah
    add ax, 26
    mov [tile_y], ax

    ; Drop shadow (+2, +2)
    mov bx, [tile_x]
    add bx, 2
    mov dx, [tile_y]
    add dx, 2
    mov cx, 71
    mov si, 56
    mov al, PAL_SHADOW
    call vgfx_fill_rect

    ; Card fill (selected vs normal)
    mov al, [tile_idx]
    cmp al, [tui_sel]
    je .sel_fill
    mov al, PAL_CARD
    jmp .do_fill
.sel_fill:
    mov al, PAL_CARD_SEL
.do_fill:
    mov bx, [tile_x]
    mov dx, [tile_y]
    mov cx, 71
    mov si, 56
    call vgfx_fill_rect

    ; Card border (double cyan border if selected, 1px subtle border otherwise)
    mov al, [tile_idx]
    cmp al, [tui_sel]
    je .sel_border
    mov al, PAL_BORDER
    call vgfx_draw_rect
    jmp .after_border
.sel_border:
    mov al, PAL_CYAN
    call vgfx_draw_rect
    inc bx
    inc dx
    sub cx, 2
    sub si, 2
    call vgfx_draw_rect
.after_border:

    ; Category indicator dot in top-right of card
    xor bh, bh
    mov bl, [tile_idx]
    mov al, [tile_accents + bx]
    mov bx, [tile_x]
    add bx, 62
    mov dx, [tile_y]
    add dx, 5
    mov cx, 4
    mov si, 4
    call vgfx_fill_rect

    ; Draw custom pixel-art icon for this module
    call gfx_draw_icon

    ; Draw short centered label at y + 43
    xor bh, bh
    mov bl, [tile_idx]
    shl bx, 1
    mov si, [tile_short_names + bx]
    mov bx, [tile_x]
    add bx, 7
    mov dx, [tile_y]
    add dx, 43
    mov al, [tile_idx]
    cmp al, [tui_sel]
    je .sel_lbl
    mov al, PAL_MUTED
    jmp .do_lbl
.sel_lbl:
    mov al, PAL_TEXT
.do_lbl:
    call vgfx_draw_str

    popa
    ret

; -----------------------------------------------------------------------------
; gfx_draw_icon: Draw crisp pixel-art icon at ([tile_x]+20, [tile_y]+10)
;   Changes to an alternate active/hovered image when [tile_idx] == [tui_sel]!
; -----------------------------------------------------------------------------
gfx_draw_icon:
    pusha
    mov al, [tile_idx]
    cmp al, [tui_sel]
    je .hover_dispatch

    cmp al, 0
    je .ic_snake
    cmp al, 1
    je .ic_bricks
    cmp al, 2
    je .ic_sort
    cmp al, 3
    je .ic_ray3d
    cmp al, 4
    je .ic_sysinfo
    cmp al, 5
    je .ic_hexdump
    cmp al, 6
    je .ic_clock
    jmp .ic_piano

.hover_dispatch:
    cmp al, 0
    je .ic_snake_h
    cmp al, 1
    je .ic_bricks_h
    cmp al, 2
    je .ic_sort_h
    cmp al, 3
    je .ic_ray3d_h
    cmp al, 4
    je .ic_sysinfo_h
    cmp al, 5
    je .ic_hexdump_h
    cmp al, 6
    je .ic_clock_h
    jmp .ic_piano_h

.ic_snake:
    ; Emerald snake segments + rose apple
    mov bx, [tile_x]
    add bx, 20
    mov dx, [tile_y]
    add dx, 24
    mov cx, 16
    mov si, 5
    mov al, PAL_GREEN
    call vgfx_fill_rect
    add bx, 11
    sub dx, 11
    mov cx, 5
    mov si, 16
    call vgfx_fill_rect
    mov cx, 13
    mov si, 5
    call vgfx_fill_rect
    ; Apple
    mov bx, [tile_x]
    add bx, 22
    mov dx, [tile_y]
    add dx, 13
    mov cx, 5
    mov si, 5
    mov al, PAL_ROSE
    call vgfx_fill_rect
    jmp .ic_done

.ic_bricks:
    ; Two rows of colored bricks + ball + cyan paddle
    mov bx, [tile_x]
    add bx, 17
    mov dx, [tile_y]
    add dx, 10
    mov cx, 11
    mov si, 4
    mov al, PAL_ROSE
    call vgfx_fill_rect
    add bx, 13
    mov al, PAL_AMBER
    call vgfx_fill_rect
    add bx, 13
    mov al, PAL_ROSE
    call vgfx_fill_rect

    mov bx, [tile_x]
    add bx, 17
    add dx, 6
    mov al, PAL_GREEN
    call vgfx_fill_rect
    add bx, 13
    mov al, PAL_CYAN
    call vgfx_fill_rect
    add bx, 13
    mov al, PAL_GREEN
    call vgfx_fill_rect

    ; Ball
    mov bx, [tile_x]
    add bx, 34
    mov dx, [tile_y]
    add dx, 24
    mov cx, 3
    mov si, 3
    mov al, PAL_TEXT
    call vgfx_fill_rect

    ; Paddle
    mov bx, [tile_x]
    add bx, 24
    mov dx, [tile_y]
    add dx, 31
    mov cx, 22
    mov si, 4
    mov al, PAL_CYAN
    call vgfx_fill_rect
    jmp .ic_done

.ic_sort:
    ; 5 vertical sorting bars
    mov bx, [tile_x]
    add bx, 19
    mov dx, [tile_y]
    add dx, 25
    mov cx, 5
    mov si, 10
    mov al, PAL_AMBER
    call vgfx_fill_rect

    add bx, 7
    sub dx, 8
    mov si, 18
    mov al, PAL_CYAN
    call vgfx_fill_rect

    add bx, 7
    add dx, 5
    mov si, 13
    mov al, PAL_AMBER
    call vgfx_fill_rect

    add bx, 7
    sub dx, 12
    mov si, 25
    mov al, PAL_GREEN
    call vgfx_fill_rect

    add bx, 7
    add dx, 9
    mov si, 16
    mov al, PAL_AMBER
    call vgfx_fill_rect
    jmp .ic_done

.ic_ray3d:
    ; Nested 3D perspective wireframe corridor
    mov bx, [tile_x]
    add bx, 19
    mov dx, [tile_y]
    add dx, 10
    mov cx, 33
    mov si, 25
    mov al, PAL_AMBER
    call vgfx_draw_rect

    add bx, 5
    add dx, 4
    sub cx, 10
    sub si, 8
    mov al, PAL_BORDER_HI
    call vgfx_draw_rect

    add bx, 5
    add dx, 4
    sub cx, 10
    sub si, 8
    mov al, PAL_CYAN
    call vgfx_draw_rect

    add bx, 3
    add dx, 2
    sub cx, 6
    sub si, 4
    mov al, PAL_CYAN_DIM
    call vgfx_fill_rect
    jmp .ic_done

.ic_sysinfo:
    ; CPU chip with pins & glowing core
    mov bx, [tile_x]
    add bx, 25
    mov dx, [tile_y]
    add dx, 12
    mov cx, 21
    mov si, 21
    mov al, PAL_CYAN
    call vgfx_draw_rect
    add bx, 4
    add dx, 4
    sub cx, 8
    sub si, 8
    mov al, PAL_CYAN_DIM
    call vgfx_fill_rect
    mov al, PAL_CYAN
    call vgfx_draw_rect
    ; Pins top & bottom
    mov bx, [tile_x]
    add bx, 29
    mov dx, [tile_y]
    add dx, 9
    mov cx, 2
    mov si, 3
    mov al, PAL_AMBER
    call vgfx_fill_rect
    add bx, 6
    call vgfx_fill_rect
    add bx, 6
    call vgfx_fill_rect
    mov bx, [tile_x]
    add bx, 29
    mov dx, [tile_y]
    add dx, 33
    call vgfx_fill_rect
    add bx, 6
    call vgfx_fill_rect
    add bx, 6
    call vgfx_fill_rect
    jmp .ic_done

.ic_hexdump:
    ; Hex memory grid with "0x" glyph
    mov bx, [tile_x]
    add bx, 19
    mov dx, [tile_y]
    add dx, 10
    mov cx, 33
    mov si, 25
    mov al, PAL_BORDER_HI
    call vgfx_draw_rect
    mov si, gfx_ic_hex1
    mov bx, [tile_x]
    add bx, 24
    mov dx, [tile_y]
    add dx, 14
    mov al, PAL_AMBER
    call vgfx_draw_str
    mov si, gfx_ic_hex2
    mov bx, [tile_x]
    add bx, 24
    mov dx, [tile_y]
    add dx, 24
    mov al, PAL_CYAN
    call vgfx_draw_str
    jmp .ic_done

.ic_clock:
    ; Clock bezel + hands
    mov bx, [tile_x]
    add bx, 23
    mov dx, [tile_y]
    add dx, 10
    mov cx, 25
    mov si, 25
    mov al, PAL_CYAN
    call vgfx_draw_rect
    ; Hour hand (up)
    mov bx, [tile_x]
    add bx, 35
    mov dx, [tile_y]
    add dx, 15
    mov cx, 2
    mov si, 8
    mov al, PAL_TEXT
    call vgfx_fill_rect
    ; Minute hand (right)
    mov bx, [tile_x]
    add bx, 35
    mov dx, [tile_y]
    add dx, 22
    mov cx, 8
    mov si, 2
    mov al, PAL_AMBER
    call vgfx_fill_rect
    jmp .ic_done

.ic_piano:
    ; 4 white keys + 3 black sharp keys
    mov bx, [tile_x]
    add bx, 20
    mov dx, [tile_y]
    add dx, 12
    mov cx, 7
    mov si, 22
    mov al, PAL_TEXT
    call vgfx_fill_rect
    add bx, 8
    call vgfx_fill_rect
    add bx, 8
    call vgfx_fill_rect
    add bx, 8
    call vgfx_fill_rect

    mov bx, [tile_x]
    add bx, 25
    mov dx, [tile_y]
    add dx, 12
    mov cx, 4
    mov si, 12
    mov al, PAL_SHADOW
    call vgfx_fill_rect
    add bx, 8
    call vgfx_fill_rect
    add bx, 8
    call vgfx_fill_rect
    jmp .ic_done

; -----------------------------------------------------------------------------
; Alternate Hovered / Selected Pixel-Art Icons (8 modules)
; -----------------------------------------------------------------------------
.ic_snake_h:
    ; Hover: Snake lunging right with bright eye, red tongue & golden apple
    mov bx, [tile_x]
    add bx, 17
    mov dx, [tile_y]
    add dx, 24
    mov cx, 12
    mov si, 5
    mov al, PAL_GREEN
    call vgfx_fill_rect
    add bx, 7
    sub dx, 8
    mov cx, 5
    mov si, 13
    call vgfx_fill_rect
    mov cx, 17
    mov si, 5
    call vgfx_fill_rect
    ; Bright snake eye
    add bx, 12
    inc dx
    mov cx, 2
    mov si, 2
    mov al, PAL_TEXT
    call vgfx_fill_rect
    ; Flicking rose tongue
    add bx, 5
    inc dx
    mov cx, 3
    mov si, 1
    mov al, PAL_ROSE
    call vgfx_fill_rect
    ; Golden glowing apple ahead
    mov bx, [tile_x]
    add bx, 47
    mov dx, [tile_y]
    add dx, 15
    mov cx, 6
    mov si, 6
    mov al, PAL_AMBER
    call vgfx_fill_rect
    add bx, 2
    sub dx, 2
    mov cx, 2
    mov si, 2
    mov al, PAL_GREEN
    call vgfx_fill_rect
    jmp .ic_done

.ic_bricks_h:
    ; Hover: Top middle brick shattered into sparks, ball high, paddle shifted right
    mov bx, [tile_x]
    add bx, 17
    mov dx, [tile_y]
    add dx, 10
    mov cx, 11
    mov si, 4
    mov al, PAL_ROSE
    call vgfx_fill_rect
    ; Shattered debris in middle slot
    mov bx, [tile_x]
    add bx, 31
    mov dx, [tile_y]
    add dx, 9
    mov cx, 3
    mov si, 2
    mov al, PAL_AMBER
    call vgfx_fill_rect
    add bx, 6
    add dx, 3
    mov al, PAL_TEXT
    call vgfx_fill_rect
    ; Top right brick
    mov bx, [tile_x]
    add bx, 43
    mov dx, [tile_y]
    add dx, 10
    mov cx, 11
    mov si, 4
    mov al, PAL_ROSE
    call vgfx_fill_rect
    ; Second row bricks (middle cyan hit)
    mov bx, [tile_x]
    add bx, 17
    add dx, 6
    mov al, PAL_GREEN
    call vgfx_fill_rect
    add bx, 26
    call vgfx_fill_rect
    ; Ball smashing upward
    mov bx, [tile_x]
    add bx, 35
    mov dx, [tile_y]
    add dx, 17
    mov cx, 4
    mov si, 4
    mov al, PAL_AMBER
    call vgfx_fill_rect
    ; Paddle shifted right + bright highlight
    mov bx, [tile_x]
    add bx, 30
    mov dx, [tile_y]
    add dx, 31
    mov cx, 22
    mov si, 4
    mov al, PAL_CYAN
    call vgfx_fill_rect
    mov si, 1
    mov al, PAL_TEXT
    call vgfx_fill_rect
    jmp .ic_done

.ic_sort_h:
    ; Hover: All 5 bars perfectly sorted ascending in bright green + active peak!
    mov bx, [tile_x]
    add bx, 19
    mov dx, [tile_y]
    add dx, 27
    mov cx, 5
    mov si, 8
    mov al, PAL_GREEN
    call vgfx_fill_rect

    add bx, 7
    sub dx, 4
    mov si, 12
    call vgfx_fill_rect

    add bx, 7
    sub dx, 4
    mov si, 16
    call vgfx_fill_rect

    add bx, 7
    sub dx, 4
    mov si, 20
    call vgfx_fill_rect

    add bx, 7
    sub dx, 5
    mov si, 25
    mov al, PAL_AMBER
    call vgfx_fill_rect
    jmp .ic_done

.ic_ray3d_h:
    ; Hover: Illuminated 3D corridor with bright green Goal Pillar in center!
    mov bx, [tile_x]
    add bx, 17
    mov dx, [tile_y]
    add dx, 9
    mov cx, 37
    mov si, 27
    mov al, PAL_CYAN
    call vgfx_draw_rect

    add bx, 5
    add dx, 4
    sub cx, 10
    sub si, 8
    mov al, PAL_AMBER
    call vgfx_draw_rect

    add bx, 5
    add dx, 4
    sub cx, 10
    sub si, 8
    mov al, PAL_ROSE
    call vgfx_draw_rect

    ; Glowing Green Goal Pillar in corridor center
    mov bx, [tile_x]
    add bx, 32
    mov dx, [tile_y]
    add dx, 18
    mov cx, 7
    mov si, 10
    mov al, PAL_GREEN
    call vgfx_fill_rect
    add bx, 2
    add dx, 2
    mov cx, 3
    mov si, 6
    mov al, PAL_TEXT
    call vgfx_fill_rect
    jmp .ic_done

.ic_sysinfo_h:
    ; Hover: Powered-up CPU chip with glowing amber core, green LED & 12 pins!
    mov bx, [tile_x]
    add bx, 25
    mov dx, [tile_y]
    add dx, 12
    mov cx, 21
    mov si, 21
    mov al, PAL_AMBER
    call vgfx_draw_rect
    add bx, 3
    add dx, 3
    sub cx, 6
    sub si, 6
    mov al, PAL_CYAN
    call vgfx_fill_rect
    add bx, 4
    add dx, 4
    sub cx, 8
    sub si, 8
    mov al, PAL_GREEN
    call vgfx_fill_rect
    ; Top & bottom pins
    mov bx, [tile_x]
    add bx, 29
    mov dx, [tile_y]
    add dx, 9
    mov cx, 2
    mov si, 3
    mov al, PAL_TEXT
    call vgfx_fill_rect
    add bx, 6
    call vgfx_fill_rect
    add bx, 6
    call vgfx_fill_rect
    mov bx, [tile_x]
    add bx, 29
    mov dx, [tile_y]
    add dx, 33
    call vgfx_fill_rect
    add bx, 6
    call vgfx_fill_rect
    add bx, 6
    call vgfx_fill_rect
    ; Side pins (left & right)
    mov bx, [tile_x]
    add bx, 22
    mov dx, [tile_y]
    add dx, 16
    mov cx, 3
    mov si, 2
    mov al, PAL_AMBER
    call vgfx_fill_rect
    add dx, 6
    call vgfx_fill_rect
    add dx, 6
    call vgfx_fill_rect
    mov bx, [tile_x]
    add bx, 46
    mov dx, [tile_y]
    add dx, 16
    call vgfx_fill_rect
    add dx, 6
    call vgfx_fill_rect
    add dx, 6
    call vgfx_fill_rect
    jmp .ic_done

.ic_hexdump_h:
    ; Hover: Lit cyan memory box showing live INT 80h / IVT jump!
    mov bx, [tile_x]
    add bx, 19
    mov dx, [tile_y]
    add dx, 10
    mov cx, 33
    mov si, 25
    mov al, PAL_CYAN_DIM
    call vgfx_fill_rect
    mov al, PAL_CYAN
    call vgfx_draw_rect
    mov si, gfx_ic_hex1_hi
    mov bx, [tile_x]
    add bx, 24
    mov dx, [tile_y]
    add dx, 14
    mov al, PAL_GREEN
    call vgfx_draw_str
    mov si, gfx_ic_hex2_hi
    mov bx, [tile_x]
    add bx, 24
    mov dx, [tile_y]
    add dx, 24
    mov al, PAL_AMBER
    call vgfx_draw_str
    jmp .ic_done

.ic_clock_h:
    ; Hover: Alarm clock with amber bezel, top bells & shifted hands
    mov bx, [tile_x]
    add bx, 23
    mov dx, [tile_y]
    add dx, 11
    mov cx, 25
    mov si, 24
    mov al, PAL_AMBER
    call vgfx_draw_rect
    ; Top alarm bells
    mov bx, [tile_x]
    add bx, 22
    mov dx, [tile_y]
    add dx, 8
    mov cx, 6
    mov si, 3
    mov al, PAL_ROSE
    call vgfx_fill_rect
    add bx, 21
    call vgfx_fill_rect
    ; Shifted hands (down + left) + bright green pivot
    mov bx, [tile_x]
    add bx, 35
    mov dx, [tile_y]
    add dx, 22
    mov cx, 2
    mov si, 8
    mov al, PAL_CYAN
    call vgfx_fill_rect
    mov bx, [tile_x]
    add bx, 28
    mov dx, [tile_y]
    add dx, 22
    mov cx, 8
    mov si, 2
    mov al, PAL_TEXT
    call vgfx_fill_rect
    mov bx, [tile_x]
    add bx, 34
    mov dx, [tile_y]
    add dx, 21
    mov cx, 4
    mov si, 4
    mov al, PAL_GREEN
    call vgfx_fill_rect
    jmp .ic_done

.ic_piano_h:
    ; Hover: Pressed cyan & amber keys + floating musical note!
    mov bx, [tile_x]
    add bx, 20
    mov dx, [tile_y]
    add dx, 14
    mov cx, 7
    mov si, 20
    mov al, PAL_TEXT
    call vgfx_fill_rect
    add bx, 8
    mov al, PAL_CYAN                ; Pressed key 1
    call vgfx_fill_rect
    add bx, 8
    mov al, PAL_TEXT
    call vgfx_fill_rect
    add bx, 8
    mov al, PAL_AMBER               ; Pressed key 2
    call vgfx_fill_rect

    mov bx, [tile_x]
    add bx, 25
    mov dx, [tile_y]
    add dx, 14
    mov cx, 4
    mov si, 11
    mov al, PAL_SHADOW
    call vgfx_fill_rect
    add bx, 8
    call vgfx_fill_rect
    add bx, 8
    call vgfx_fill_rect

    ; Floating eighth-note glyph above keys
    mov bx, [tile_x]
    add bx, 31
    mov dx, [tile_y]
    add dx, 8
    mov cx, 8
    mov si, 2
    mov al, PAL_ROSE
    call vgfx_fill_rect
    mov cx, 2
    mov si, 5
    call vgfx_fill_rect
    add bx, 6
    call vgfx_fill_rect

.ic_done:
    popa
    ret

; -----------------------------------------------------------------------------
; gfx_draw_inspector: Render selected module details in Bottom Dock (y=158..184)
; -----------------------------------------------------------------------------
gfx_draw_inspector:
    pusha

    ; Clear upper dock area (keep shortcut hint at y=187)
    mov bx, 0
    mov dx, 158
    mov cx, 320
    mov si, 26
    mov al, PAL_DOCK
    call vgfx_fill_rect

    ; Full title (left)
    xor bh, bh
    mov bl, [tui_sel]
    shl bx, 1
    mov si, [tui_names + bx]
    mov bx, 8
    mov dx, 161
    mov al, PAL_TEXT
    call vgfx_draw_str

    ; Type badge (right)
    xor bh, bh
    mov bl, [tui_sel]
    mov al, [tile_accents + bx]
    push ax
    shl bx, 1
    mov si, [tui_types_short + bx]
    pop ax
    mov bx, 248
    mov dx, 161
    call vgfx_draw_str

    ; Description line
    xor bh, bh
    mov bl, [tui_sel]
    shl bx, 1
    mov si, [tui_desc1 + bx]
    mov bx, 8
    mov dx, 173
    mov al, PAL_MUTED
    call vgfx_draw_str

    popa
    ret

; -----------------------------------------------------------------------------
; gfx_draw_clock: Draw live BIOS RTC HH:MM:SS in top-right taskbar
; -----------------------------------------------------------------------------
gfx_draw_clock:
    pusha
    mov ah, 0x02
    int 0x1A
    mov [tui_ch], ch
    mov [tui_cm], cl
    mov [tui_cs], dh

    ; Clear clock background
    mov bx, 248
    mov dx, 4
    mov cx, 68
    mov si, 10
    mov al, PAL_TOPBAR
    call vgfx_fill_rect

    mov dx, 5
    mov cl, PAL_CYAN
    mov al, [tui_ch]
    mov bx, 250
    call vgfx_draw_hex8

    mov byte [vgfx_col], PAL_MUTED
    mov al, ':'
    mov bx, 266
    call vgfx_draw_char

    mov al, [tui_cm]
    mov bx, 274
    call vgfx_draw_hex8

    mov byte [vgfx_col], PAL_MUTED
    mov al, ':'
    mov bx, 290
    call vgfx_draw_char

    mov al, [tui_cs]
    mov bx, 298
    call vgfx_draw_hex8

    popa
    ret

; =============================================================================
; PART 2: Interactive CLI Shell (80x25 Text Mode)
; =============================================================================
cli_shell:
.reset_screen:
    mov bl, 0x07
    call vtxt_clear

    mov dh, 0
    mov al, ' '
    mov bl, 0x1F
    call vtxt_fill_row
    mov si, cli_header
    mov dh, 0
    mov dl, 2
    mov bl, 0x1E
    call vtxt_print_at

    mov si, cli_banner
    mov dh, 2
    mov dl, 2
    mov bl, 0x0B
    call vtxt_print_at

    mov byte [cli_row], 4

.prompt_loop:
    cmp byte [cli_row], 23
    jb .row_ok
    jmp .reset_screen
.row_ok:
    mov dh, [cli_row]
    mov dl, 2
    mov si, cli_prompt
    mov bl, 0x0A
    call vtxt_print_at

    mov di, cli_buf
    mov cx, 48
    mov dh, [cli_row]
    mov dl, 9
    mov bl, 0x0F
    call kbd_read_line

    ; Tab -> return to VGA Graphical Desktop
    cmp al, 0x09
    je .back_tui

    inc byte [cli_row]
    test cx, cx
    jz .prompt_loop

    mov si, cli_buf
    mov di, cmd_help
    call str_eq
    jc .do_help

    mov si, cli_buf
    mov di, cmd_menu
    call str_eq
    jc .back_tui

    mov si, cli_buf
    mov di, cmd_clear
    call str_eq
    jc .reset_screen

    mov si, cli_buf
    mov di, cmd_ls
    call str_eq
    jc .do_ls

    mov si, cli_buf
    mov di, cmd_reboot
    call str_eq
    jc .do_reboot

    mov si, cli_buf
    mov di, cmd_snake
    call str_eq
    jc .run_0

    mov si, cli_buf
    mov di, cmd_bricks
    call str_eq
    jc .run_1

    mov si, cli_buf
    mov di, cmd_sort
    call str_eq
    jc .run_2

    mov si, cli_buf
    mov di, cmd_ray3d
    call str_eq
    jc .run_3

    mov si, cli_buf
    mov di, cmd_sysinfo
    call str_eq
    jc .run_4

    mov si, cli_buf
    mov di, cmd_hexdump
    call str_eq
    jc .run_5

    mov si, cli_buf
    mov di, cmd_clock
    call str_eq
    jc .run_6

    mov si, cli_buf
    mov di, cmd_piano
    call str_eq
    jc .run_7

    mov si, cli_unknown
    mov dh, [cli_row]
    mov dl, 2
    mov bl, 0x0C
    call vtxt_print_at
    inc byte [cli_row]
    jmp .prompt_loop

.do_help:
    mov si, cli_help1
    call cli_println
    mov si, cli_help2
    call cli_println
    mov si, cli_help3
    call cli_println
    jmp .prompt_loop

.do_ls:
    mov si, cli_ls1
    call cli_println
    mov si, cli_ls2
    call cli_println
    mov si, cli_ls3
    call cli_println
    mov si, cli_ls4
    call cli_println
    jmp .prompt_loop

.do_reboot:
    jmp os_reboot

.run_0: mov bl, 0
        jmp .exec_app
.run_1: mov bl, 1
        jmp .exec_app
.run_2: mov bl, 2
        jmp .exec_app
.run_3: mov bl, 3
        jmp .exec_app
.run_4: mov bl, 4
        jmp .exec_app
.run_5: mov bl, 5
        jmp .exec_app
.run_6: mov bl, 6
        jmp .exec_app
.run_7: mov bl, 7
.exec_app:
    call run_item_by_index
    jmp .reset_screen

.back_tui:
    ret

cli_println:
    push dx
    push bx
    cmp byte [cli_row], 23
    jb .ok
    mov byte [cli_row], 22
.ok:
    mov dh, [cli_row]
    mov dl, 2
    mov bl, 0x07
    call vtxt_print_at
    inc byte [cli_row]
    pop bx
    pop dx
    ret

; -----------------------------------------------------------------------------
; str_eq: Compare null-term DS:SI and DS:DI (case-insensitive) -> CF=1 if equal
; -----------------------------------------------------------------------------
str_eq:
    push ax
    push si
    push di
.loop:
    mov al, [si]
    mov ah, [di]
    cmp al, 'A'
    jb .al_ok
    cmp al, 'Z'
    ja .al_ok
    add al, 32
.al_ok:
    cmp al, ah
    jne .ne
    test al, al
    jz .eq
    inc si
    inc di
    jmp .loop
.eq:
    stc
    jmp .done
.ne:
    clc
.done:
    pop di
    pop si
    pop ax
    ret

; =============================================================================
; PART 3: Unified App & Utility Dispatcher + Disk Program Loader
; =============================================================================
run_item_by_index:
    cmp bl, 0
    je .a_snake
    cmp bl, 1
    je .a_bricks
    cmp bl, 2
    je .a_sort
    cmp bl, 3
    je .a_ray3d
    cmp bl, 4
    je .u_sysinfo
    cmp bl, 5
    je .u_hexdump
    cmp bl, 6
    je .u_clock
    cmp bl, 7
    je .u_piano
    ret

.a_snake:
    mov ax, 33
    mov cx, 16
    jmp launch_disk_app
.a_bricks:
    mov ax, 49
    mov cx, 16
    jmp launch_disk_app
.a_sort:
    mov ax, 65
    mov cx, 16
    jmp launch_disk_app
.a_ray3d:
    mov ax, 81
    mov cx, 32
    jmp launch_disk_app
.u_sysinfo:
    jmp util_sysinfo
.u_hexdump:
    jmp util_hexdump
.u_clock:
    jmp util_clock
.u_piano:
    jmp util_piano

; -----------------------------------------------------------------------------
; launch_disk_app: Load CX sectors from LBA AX into 0x2000:0x0000 and far-call
; -----------------------------------------------------------------------------
launch_disk_app:
    pusha
    push ds
    push es

    mov dx, APP_SEG
    mov es, dx
    xor bx, bx
    call disk_load_sectors
    jc .load_fail

    call APP_SEG:0x0000

    mov ax, 0x1000
    mov ds, ax
    mov es, ax
    call snd_stop
    call vtxt_set_mode03

    pop es
    pop ds
    popa
    ret

.load_fail:
    mov ax, 0x1000
    mov ds, ax
    mov bl, 0x4F
    call vtxt_clear
    mov si, msg_app_err
    mov dh, 12
    mov dl, 20
    mov bl, 0x4F
    call vtxt_print_at
    call kbd_wait_key
    pop es
    pop ds
    popa
    ret

os_reboot:
    jmp 0xFFFF:0x0000

; =============================================================================
; Shell Data
; =============================================================================
tui_sel:    db 0
tui_ch:     db 0
tui_cm:     db 0
tui_cs:     db 0
tile_idx:   db 0
tile_x:     dw 0
tile_y:     dw 0
cli_row:    db 4
cli_buf:    times 64 db 0

gfx_badge_86:     db '86', 0
gfx_topbar_title: db 'AsmOS', 0
gfx_topbar_sub:   db '16-bit x86', 0
gfx_footer_hint:  db '[Arrows] Move  [Enter] Run  [Tab] CLI', 0
gfx_ic_hex1:      db '0xF', 0
gfx_ic_hex2:      db 'A00', 0
gfx_ic_hex1_hi:   db '80h', 0
gfx_ic_hex2_hi:   db 'IVT', 0

tile_accents:
    db PAL_GREEN, PAL_GREEN, PAL_AMBER, PAL_AMBER, PAL_CYAN, PAL_CYAN, PAL_CYAN, PAL_CYAN

tile_short_names:
    dw sn_0, sn_1, sn_2, sn_3, sn_4, sn_5, sn_6, sn_7
sn_0: db ' Snake ', 0
sn_1: db ' Bricks', 0
sn_2: db 'SortViz', 0
sn_3: db ' Ray3D ', 0
sn_4: db 'SysInfo', 0
sn_5: db 'HexDump', 0
sn_6: db ' Clock ', 0
sn_7: db ' Piano ', 0

tui_names:
    dw nm_0, nm_1, nm_2, nm_3, nm_4, nm_5, nm_6, nm_7
nm_0: db '1. Snake Arcade', 0
nm_1: db '2. Brick Breaker', 0
nm_2: db '3. Sorting Visualizer', 0
nm_3: db '4. 3D Raycaster Maze', 0
nm_4: db '5. System & HW Info', 0
nm_5: db '6. Hex RAM Inspector', 0
nm_6: db '7. Live RTC Clock', 0
nm_7: db '8. PC Speaker Piano', 0

tui_types_short:
    dw ts_app, ts_app, ts_vga, ts_vga, ts_sys, ts_sys, ts_sys, ts_sys
ts_app: db 'DISK APP', 0
ts_vga: db 'VGA 13h ', 0
ts_sys: db 'KERNEL  ', 0

tui_desc1:
    dw d1_0, d1_1, d1_2, d1_3, d1_4, d1_5, d1_6, d1_7
d1_0: db 'Ring-buffer Snake + PC Speaker SFX', 0
d1_1: db 'Multi-row Brick Breaker + physics', 0
d1_2: db 'Bubble/Insert/Select/Merge + audio', 0
d1_3: db '3D Raycaster + sin/cos LUT + map', 0
d1_4: db 'CPUID, BIOS INT 12h RAM & seg map', 0
d1_5: db 'Live SEG:OFF RAM Hex + ASCII view', 0
d1_6: db 'Big 5x5 ASCII BIOS RTC live clock', 0
d1_7: db '8-bit synth via PIT Channel 2 I/O', 0

cli_header:  db 'AsmOS CLI Shell  |  Type "help" for commands, or press [TAB] for Desktop', 0
cli_banner:  db 'Welcome to AsmOS v1.0 Command Line Interface.', 0
cli_prompt:  db 'asmos> ', 0
cli_unknown: db 'Unknown command. Type "help" or press TAB for desktop.', 0
cli_help1:   db 'Commands: help, menu, ls, clear, reboot', 0
cli_help2:   db 'Apps    : snake, bricks, sort, ray3d', 0
cli_help3:   db 'Utils   : sysinfo, hexdump, clock, piano', 0
cli_ls1:     db 'Disk Modules (1.44MB Floppy Image):', 0
cli_ls2:     db '  snake.bin   (LBA 33,  8KB)   bricks.bin    (LBA 49,  8KB)', 0
cli_ls3:     db '  sortviz.bin (LBA 65,  8KB)   ray3d.bin     (LBA 81, 16KB)', 0
cli_ls4:     db '  [+4 kernel utils built-in]', 0

cmd_help:    db 'help', 0
cmd_menu:    db 'menu', 0
cmd_clear:   db 'clear', 0
cmd_ls:      db 'ls', 0
cmd_reboot:  db 'reboot', 0
cmd_snake:   db 'snake', 0
cmd_bricks:  db 'bricks', 0
cmd_sort:    db 'sort', 0
cmd_ray3d:   db 'ray3d', 0
cmd_sysinfo: db 'sysinfo', 0
cmd_hexdump: db 'hexdump', 0
cmd_clock:   db 'clock', 0
cmd_piano:   db 'piano', 0

msg_app_err: db 'ERROR: Failed to load app from disk! Press any key...', 0
