; =============================================================================
; AsmOS - Hybrid Shell: Retro TUI App Launcher + Interactive CLI Shell
; =============================================================================

APP_SEG         equ 0x2000
TUI_ITEM_COUNT  equ 8

; -----------------------------------------------------------------------------
; shell_main: Entry point from kernel. Starts in TUI Launcher; Tab switches CLI
; -----------------------------------------------------------------------------
shell_main:
    mov byte [tui_sel], 0
.tui_loop:
    call tui_launcher
    cmp al, 1                       ; 1 = switch to CLI
    je .cli_mode
    jmp .tui_loop
.cli_mode:
    call cli_shell
    jmp .tui_loop

; =============================================================================
; PART 1: Visual TUI App Launcher
; =============================================================================
tui_launcher:
.full_redraw:
    mov bl, 0x1F
    call vtxt_clear

    ; Top Header Bar
    mov dh, 0
    mov al, ' '
    mov bl, 0x30
    call vtxt_fill_row
    mov si, tui_header
    mov dh, 0
    mov dl, 2
    mov bl, 0x30
    call vtxt_print_at

    ; Left Menu Box (rows 2..22, cols 2..36)
    mov dh, 2
    mov dl, 2
    mov ch, 21
    mov cl, 35
    mov bl, 0x1F
    call vtxt_draw_box
    mov si, tui_menu_title
    mov dh, 2
    mov dl, 7
    mov bl, 0x1E
    call vtxt_print_at

    ; Right Info Box (rows 2..22, cols 39..77)
    mov dh, 2
    mov dl, 39
    mov ch, 21
    mov cl, 39
    mov bl, 0x1F
    call vtxt_draw_box
    mov si, tui_info_title
    mov dh, 2
    mov dl, 48
    mov bl, 0x1E
    call vtxt_print_at

    ; Static OS badge inside right box bottom
    mov si, tui_badge1
    mov dh, 17
    mov dl, 42
    mov bl, 0x1B
    call vtxt_print_at
    mov si, tui_badge2
    mov dh, 18
    mov dl, 42
    mov bl, 0x17
    call vtxt_print_at
    mov si, tui_badge3
    mov dh, 19
    mov dl, 42
    call vtxt_print_at

    ; Bottom Status Bar
    mov dh, 24
    mov al, ' '
    mov bl, 0x70
    call vtxt_fill_row
    mov si, tui_footer
    mov dh, 24
    mov dl, 2
    mov bl, 0x70
    call vtxt_print_at

.draw_items:
    ; Draw all 8 items
    xor bx, bx
.item_loop:
    push bx
    mov dh, bl
    shl dh, 1
    add dh, 4                       ; Row = 4, 6, 8, ..., 20

    ; Highlight if BL == tui_sel
    mov cl, 0x1F                    ; Normal attr
    cmp bl, [tui_sel]
    jne .not_sel
    mov cl, 0x70                    ; Selected highlight (black on light gray)
.not_sel:
    ; Fill 31 chars inside left box (cols 4..34)
    push bx
    push cx
    mov dl, 4
    mov al, ' '
    mov bl, cl
    mov cx, 31
.fill_l:
    call vtxt_putchar_at
    inc dl
    loop .fill_l
    pop cx
    pop bx

    ; Print arrow if selected
    cmp bl, [tui_sel]
    jne .no_arrow
    mov al, 0x10                    ; ►
    mov dl, 5
    push bx
    mov bl, cl
    call vtxt_putchar_at
    pop bx
.no_arrow:
    ; Print item label
    shl bx, 1
    mov si, [tui_names + bx]
    mov dl, 7
    mov bl, cl
    call vtxt_print_at

    pop bx
    inc bx
    cmp bx, TUI_ITEM_COUNT
    jb .item_loop

    ; Update Right Info Panel for selected item
    call tui_draw_desc

.poll_loop:
    ; Update live RTC clock in top-right header
    call tui_draw_clock

    mov cx, 1
    call tmr_delay_ticks
    call kbd_poll_key
    test ax, ax
    jz .poll_loop

    cmp ah, KEY_UP
    je .move_up
    cmp ah, KEY_DOWN
    je .move_down
    cmp ah, KEY_TAB
    je .to_cli
    cmp al, 13
    je .launch
    cmp al, 'r'
    je .do_reboot
    cmp al, 'R'
    je .do_reboot
    jmp .poll_loop

.move_up:
    cmp byte [tui_sel], 0
    je .wrap_bot
    dec byte [tui_sel]
    jmp .draw_items
.wrap_bot:
    mov byte [tui_sel], TUI_ITEM_COUNT - 1
    jmp .draw_items

.move_down:
    inc byte [tui_sel]
    cmp byte [tui_sel], TUI_ITEM_COUNT
    jb .draw_items
    mov byte [tui_sel], 0
    jmp .draw_items

.to_cli:
    mov al, 1
    ret

.do_reboot:
    jmp os_reboot

.launch:
    xor bh, bh
    mov bl, [tui_sel]
    call run_item_by_index
    jmp .full_redraw

; -----------------------------------------------------------------------------
; tui_draw_desc: Render description lines for [tui_sel] in right info panel
; -----------------------------------------------------------------------------
tui_draw_desc:
    pusha
    ; Clear interior rows 5..14, cols 41..75
    mov dh, 5
.clr_r:
    mov dl, 41
    mov cx, 35
    mov al, ' '
    mov bl, 0x1F
.clr_c:
    call vtxt_putchar_at
    inc dl
    loop .clr_c
    inc dh
    cmp dh, 15
    jb .clr_r

    xor bh, bh
    mov bl, [tui_sel]
    shl bx, 1

    mov si, [tui_types + bx]
    mov dh, 5
    mov dl, 42
    mov bl, 0x1E
    call vtxt_print_at

    xor bh, bh
    mov bl, [tui_sel]
    shl bx, 1
    mov si, [tui_desc1 + bx]
    mov dh, 8
    mov dl, 42
    mov bl, 0x1F
    call vtxt_print_at

    xor bh, bh
    mov bl, [tui_sel]
    shl bx, 1
    mov si, [tui_desc2 + bx]
    mov dh, 10
    mov dl, 42
    mov bl, 0x1B
    call vtxt_print_at

    xor bh, bh
    mov bl, [tui_sel]
    shl bx, 1
    mov si, [tui_desc3 + bx]
    mov dh, 12
    mov dl, 42
    mov bl, 0x1A
    call vtxt_print_at

    popa
    ret

; -----------------------------------------------------------------------------
; tui_draw_clock: Draw HH:MM:SS in top-right of row 0 (cols 70..77)
; -----------------------------------------------------------------------------
tui_draw_clock:
    pusha
    mov ah, 0x02
    int 0x1A
    mov [tui_ch], ch
    mov [tui_cm], cl
    mov [tui_cs], dh

    mov dh, 0
    mov cl, 0x30
    mov al, [tui_ch]
    mov dl, 70
    call vtxt_print_hex8_at
    mov al, ':'
    mov bl, 0x30
    mov dl, 72
    call vtxt_putchar_at
    mov al, [tui_cm]
    mov dl, 73
    call vtxt_print_hex8_at
    mov al, ':'
    mov dl, 75
    call vtxt_putchar_at
    mov al, [tui_cs]
    mov dl, 76
    call vtxt_print_hex8_at
    popa
    ret

; =============================================================================
; PART 2: Interactive CLI Shell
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
    ; Wrap/clear if near bottom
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

    ; Tab -> return to TUI Launcher
    cmp al, 0x09
    je .back_tui

    inc byte [cli_row]
    test cx, cx
    jz .prompt_loop

    ; Match command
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

    ; Unknown command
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
    ; Lowercase AL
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

    ; Far-call loaded app at 0x2000:0x0000
    call APP_SEG:0x0000

    ; Restore kernel segments & clean up hardware state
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
    ; Warm reboot via BIOS vector FFFF:0000
    jmp 0xFFFF:0x0000

; =============================================================================
; Shell Data
; =============================================================================
tui_sel:    db 0
tui_ch:     db 0
tui_cm:     db 0
tui_cs:     db 0
cli_row:    db 4
cli_buf:    times 64 db 0

tui_header:     db 'AsmOS v1.0  |  16-bit Real-Mode Micro-OS (Pure x86 Assembly)', 0
tui_menu_title: db ' [ Applications & Utilities ] ', 0
tui_info_title: db ' [ Selected Module Info ] ', 0
tui_footer:     db '[Up/Dn] Select  [Enter] Launch  [Tab] CLI Shell  [R] Reboot', 0
tui_badge1:     db 'Architecture: 16-bit x86 Real Mode', 0
tui_badge2:     db 'Kernel: 0x1000:0000 | App: 0x2000', 0
tui_badge3:     db 'Syscall API : INT 80h Active', 0

tui_names:
    dw nm_0, nm_1, nm_2, nm_3, nm_4, nm_5, nm_6, nm_7
nm_0: db '1. Snake Arcade', 0
nm_1: db '2. Brick Breaker', 0
nm_2: db '3. Sorting Visualizer + Audio', 0
nm_3: db '4. 3D Raycaster Maze (VGA)', 0
nm_4: db '5. System & Hardware Info', 0
nm_5: db '6. Hex Memory Inspector', 0
nm_6: db '7. Live RTC Digital Clock', 0
nm_7: db '8. PC Speaker Piano Synth', 0

tui_types:
    dw tp_app, tp_app, tp_vga, tp_vga, tp_sys, tp_sys, tp_sys, tp_sys
tp_app: db 'Type: Loadable Disk Binary (0x2000)', 0
tp_vga: db 'Type: VGA Mode 13h App (320x200)', 0
tp_sys: db 'Type: Built-in Kernel Utility', 0

tui_desc1:
    dw d1_0, d1_1, d1_2, d1_3, d1_4, d1_5, d1_6, d1_7
d1_0: db 'Classic arcade Snake in 80x25.', 0
d1_1: db 'Multi-row colored Brick Breaker.', 0
d1_2: db 'Live Bubble/Insert/Select/Comb sort', 0
d1_3: db 'First-person 3D maze engine.', 0
d1_4: db 'Inspects CPUID, RAM & segment map.', 0
d1_5: db 'Live RAM hex + ASCII memory viewer.', 0
d1_6: db 'Big 5x5 ASCII clock via BIOS RTC.', 0
d1_7: db 'Playable 8-bit PC speaker synth.', 0

tui_desc2:
    dw d2_0, d2_1, d2_2, d2_3, d2_4, d2_5, d2_6, d2_7
d2_0: db 'Ring-buffer tail + PC speaker SFX.', 0
d2_1: db 'Real-time paddle & ball physics.', 0
d2_2: db 'with PIT audio pitch per bar height.', 0
d2_3: db 'Fixed-point sin/cos + 2D minimap.', 0
d2_4: db 'Queries BIOS INT 12h/11h & CPUID.', 0
d2_5: db 'Jump to IVT, Boot, Kernel, or BIOS.', 0
d2_6: db 'Updates live with BCD RTC decoding.', 0
d2_7: db 'Direct PIT Channel 2 port control.', 0

tui_desc3:
    dw d3_0, d3_1, d3_2, d3_3, d3_4, d3_5, d3_6, d3_7
d3_0: db 'Controls: Arrows/WASD, ESC to exit', 0
d3_1: db 'Controls: Left/Right, ESC to exit', 0
d3_2: db 'Controls: 1-4 Algo, R Shuf, ESC', 0
d3_3: db 'Controls: W/S Move, A/D Turn, ESC', 0
d3_4: db 'Controls: Any key to return', 0
d3_5: db 'Controls: Arrows, 1-5 Jump, ESC', 0
d3_6: db 'Controls: Any key to return', 0
d3_7: db 'Controls: A-K Keys, 1 Demo, ESC', 0

cli_header:  db 'AsmOS CLI Shell  |  Type "help" for commands, or press [TAB] for TUI Menu', 0
cli_banner:  db 'Welcome to AsmOS v1.0 Command Line Interface.', 0
cli_prompt:  db 'asmos> ', 0
cli_unknown: db 'Unknown command. Type "help" or press TAB for menu.', 0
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
