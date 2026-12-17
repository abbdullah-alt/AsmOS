; =============================================================================
; AsmOS Loadable App 3: VGA Mode 13h Sorting Algorithm Visualizer + Audio
; =============================================================================
; AUTO mode: 80 vertical bars (3px wide + 1px gap = 320px)
; STEP mode: 16 vertical bars (18px wide + 2px gap = 320px) for fast manual step
; Algorithms: [1] Bubble, [2] Insertion, [3] Selection, [4] Merge Sort
; Modes:      [M] Toggle AUTO (80) / STEP (16) | [SPACE] Step in Manual Mode
; =============================================================================

[BITS 16]
[ORG 0x0000]

%include "include/syscalls.inc"

MAX_BARS        equ 80
AUTO_BARS       equ 80
MANUAL_BARS     equ 16
VGA_SEG         equ 0xA000

start:
    push ds
    push es
    mov ax, cs
    mov ds, ax
    mov es, ax

    ; Enter VGA Mode 13h (320x200x256)
    mov ah, SYS_SET_VGA13
    int 0x80

    mov byte [manual_mode], 0
    call apply_mode_bars
    call init_bars
    call shuffle_bars
    call redraw_all

.menu_loop:
    mov ah, SYS_STOP_TONE
    int 0x80
    mov ah, SYS_GET_KEY
    int 0x80

    cmp ah, KEY_ESC
    je .exit_app
    cmp al, 'r'
    je .do_shuffle
    cmp al, 'R'
    je .do_shuffle
    cmp al, 'm'
    je .toggle_mode
    cmp al, 'M'
    je .toggle_mode
    cmp al, '1'
    je .run_bubble
    cmp al, '2'
    je .run_insert
    cmp al, '3'
    je .run_select
    cmp al, '4'
    je .run_merge
    jmp .menu_loop

.toggle_mode:
    xor byte [manual_mode], 1
    call apply_mode_bars
    call init_bars
    call shuffle_bars
    call redraw_all
    jmp .menu_loop

.do_shuffle:
    call apply_mode_bars
    call init_bars
    call shuffle_bars
    call redraw_all
    jmp .menu_loop

.run_bubble:
    mov byte [abort_flag], 0
    call sort_bubble
    cmp byte [abort_flag], 1
    je .exit_app
    call sweep_green
    jmp .menu_loop

.run_insert:
    mov byte [abort_flag], 0
    call sort_insertion
    cmp byte [abort_flag], 1
    je .exit_app
    call sweep_green
    jmp .menu_loop

.run_select:
    mov byte [abort_flag], 0
    call sort_selection
    cmp byte [abort_flag], 1
    je .exit_app
    call sweep_green
    jmp .menu_loop

.run_merge:
    mov byte [abort_flag], 0
    call sort_merge
    cmp byte [abort_flag], 1
    je .exit_app
    call sweep_green
    jmp .menu_loop

.exit_app:
    mov ah, SYS_STOP_TONE
    int 0x80
    mov ah, SYS_SET_TEXT03
    int 0x80
    pop es
    pop ds
    retf

; -----------------------------------------------------------------------------
; apply_mode_bars: Configure bar count & geometry for AUTO (80) vs STEP (16)
; -----------------------------------------------------------------------------
apply_mode_bars:
    cmp byte [manual_mode], 1
    je .set_manual
    mov word [num_bars], AUTO_BARS
    mov word [bar_stride], 4        ; 80 * 4 = 320 px
    mov word [bar_width], 3         ; 3px bar + 1px gap
    ret
.set_manual:
    mov word [num_bars], MANUAL_BARS
    mov word [bar_stride], 20       ; 16 * 20 = 320 px
    mov word [bar_width], 18        ; 18px bar + 2px gap
    ret

; =============================================================================
; Sorting Algorithms
; =============================================================================

; 1. Bubble Sort
sort_bubble:
    mov cx, [num_bars]
    dec cx
.outer:
    push cx
    xor si, si                      ; j = 0
.inner:
    mov al, [bars + si]
    mov ah, [bars + si + 1]
    cmp al, ah
    jbe .no_swap
    mov [bars + si], ah
    mov [bars + si + 1], al
    call viz_pair
    cmp byte [abort_flag], 1
    je .abort_pop
.no_swap:
    inc si
    loop .inner
    pop cx
    loop .outer
    ret
.abort_pop:
    pop cx
    ret

; 2. Insertion Sort
sort_insertion:
    mov si, 1
.outer:
    cmp si, [num_bars]
    jae .done
    mov di, si
.inner:
    test di, di
    jz .next_i
    mov al, [bars + di - 1]
    mov ah, [bars + di]
    cmp al, ah
    jbe .next_i
    mov [bars + di - 1], ah
    mov [bars + di], al
    push si
    mov si, di
    dec si
    call viz_pair
    pop si
    cmp byte [abort_flag], 1
    je .done
    dec di
    jmp .inner
.next_i:
    inc si
    jmp .outer
.done:
    ret

; 3. Selection Sort
sort_selection:
    xor si, si                      ; i = 0
.outer:
    mov ax, [num_bars]
    dec ax
    cmp si, ax
    jae .done
    mov bx, si                      ; min_idx = i
    mov di, si
    inc di
.inner:
    cmp di, [num_bars]
    jae .do_swap
    mov al, [bars + di]
    cmp al, [bars + bx]
    jae .next_j
    mov bx, di
.next_j:
    inc di
    jmp .inner
.do_swap:
    ; Swap bars[si] and bars[bx]
    mov al, [bars + si]
    mov ah, [bars + bx]
    mov [bars + si], ah
    mov [bars + bx], al

    ; Highlight & sound
    mov ax, si
    mov dl, 12
    call draw_bar
    mov ax, bx
    mov dl, 14
    call draw_bar
    mov al, [bars + si]
    call play_bar_tone
    call step_wait
    mov ax, si
    mov dl, 10                      ; Sorted green
    call draw_bar
    mov ax, bx
    mov dl, 11
    call draw_bar

    cmp byte [abort_flag], 1
    je .done
    inc si
    jmp .outer
.done:
    ret

; 4. Bottom-Up Iterative Merge Sort
sort_merge:
    mov word [mg_width], 1
.width_loop:
    mov ax, [mg_width]
    cmp ax, [num_bars]
    jae .done

    mov word [mg_left], 0
.left_loop:
    mov ax, [mg_left]
    cmp ax, [num_bars]
    jae .next_width

    ; mid = min(left + width, num_bars)
    mov bx, ax
    add bx, [mg_width]
    cmp bx, [num_bars]
    jbe .mid_ok
    mov bx, [num_bars]
.mid_ok:
    mov [mg_mid], bx

    ; right = min(mid + width, num_bars)
    mov cx, bx
    add cx, [mg_width]
    cmp cx, [num_bars]
    jbe .right_ok
    mov cx, [num_bars]
.right_ok:
    mov [mg_right], cx

    ; Skip merge if right half is empty (mid >= right)
    cmp bx, cx
    jae .next_left

    ; Merge [left..mid-1] (SI) and [mid..right-1] (DI) into merge_buf (BX, DS-based)
    mov si, [mg_left]
    mov di, [mg_mid]
    mov bx, [mg_left]
.merge_cmp:
    cmp si, [mg_mid]
    jae .copy_right_rem
    cmp di, [mg_right]
    jae .copy_left_rem

    mov al, [bars + si]
    cmp al, [bars + di]
    ja .take_right
    mov [merge_buf + bx], al
    inc si
    inc bx
    jmp .merge_cmp
.take_right:
    mov al, [bars + di]
    mov [merge_buf + bx], al
    inc di
    inc bx
    jmp .merge_cmp

.copy_left_rem:
    cmp si, [mg_mid]
    jae .write_back
    mov al, [bars + si]
    mov [merge_buf + bx], al
    inc si
    inc bx
    jmp .copy_left_rem

.copy_right_rem:
    cmp di, [mg_right]
    jae .write_back
    mov al, [bars + di]
    mov [merge_buf + bx], al
    inc di
    inc bx
    jmp .copy_right_rem

.write_back:
    mov si, [mg_left]
.wb_loop:
    cmp si, [mg_right]
    jae .next_left

    mov al, [merge_buf + si]
    mov [bars + si], al

    ; Visualize placement: highlight yellow, play pitch, wait, restore cyan
    mov ax, si
    mov dl, 14
    call draw_bar
    mov al, [bars + si]
    call play_bar_tone
    call step_wait
    mov ax, si
    mov dl, 11
    call draw_bar

    cmp byte [abort_flag], 1
    je .done

    inc si
    jmp .wb_loop

.next_left:
    mov ax, [mg_width]
    shl ax, 1
    add [mg_left], ax
    jmp .left_loop

.next_width:
    shl word [mg_width], 1
    jmp .width_loop

.done:
    ret

; =============================================================================
; Visualization & Audio Helpers
; =============================================================================
viz_pair:
    push ax
    push dx
    mov ax, si
    mov dl, 12                      ; Red
    call draw_bar
    mov ax, si
    inc ax
    mov dl, 14                      ; Yellow
    call draw_bar
    mov al, [bars + si + 1]
    call play_bar_tone
    call step_wait
    mov ax, si
    mov dl, 11                      ; Cyan
    call draw_bar
    mov ax, si
    inc ax
    mov dl, 11
    call draw_bar
    pop dx
    pop ax
    ret

play_bar_tone:
    push ax
    push bx
    xor ah, ah
    mov bx, 5
    mul bx
    add ax, 220
    mov bx, ax
    mov ah, SYS_PLAY_TONE
    int 0x80
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; step_wait: Auto-mode pacing (2 VSYNC frames) OR Manual step-by-step
;   - In AUTO mode: waits 2 VGA VSYNCs (~33ms), checks ESC (abort) or M (step)
;   - In STEP mode: plays brief tone, mutes, waits for SPACE/Enter/Right (next),
;                   M (switch back to AUTO), or ESC (abort).
; -----------------------------------------------------------------------------
step_wait:
    push ax
    push cx

    cmp byte [manual_mode], 1
    je .manual_wait

    ; AUTO mode: smooth pacing (2 VSYNC frames ~= 33ms per step)
    mov cx, 2
.vs_loop:
    mov ah, SYS_VSYNC
    int 0x80
    mov ah, SYS_POLL_KEY
    int 0x80
    test ax, ax
    jz .vs_next
    cmp ah, KEY_ESC
    je .set_abort
    cmp al, 'm'
    je .enter_manual
    cmp al, 'M'
    je .enter_manual
.vs_next:
    loop .vs_loop
    jmp .done

.enter_manual:
    mov byte [manual_mode], 1
    call draw_status_line

.manual_wait:
    ; Let the note sound briefly (~1 VSYNC) then mute while waiting for button
    mov ah, SYS_VSYNC
    int 0x80
    mov ah, SYS_STOP_TONE
    int 0x80

.wait_key:
    mov ah, SYS_GET_KEY
    int 0x80
    cmp ah, KEY_ESC
    je .set_abort
    cmp al, ' '                     ; SPACE -> advance 1 step
    je .done
    cmp al, 13                      ; ENTER -> advance 1 step
    je .done
    cmp ah, KEY_RIGHT               ; RIGHT -> advance 1 step
    je .done
    cmp al, 'm'                     ; M -> switch back to AUTO
    je .exit_manual
    cmp al, 'M'
    je .exit_manual
    jmp .wait_key

.exit_manual:
    mov byte [manual_mode], 0
    call draw_status_line
    jmp .done

.set_abort:
    mov byte [abort_flag], 1
.done:
    pop cx
    pop ax
    ret

short_delay:
    push ax
    mov ah, SYS_VSYNC
    int 0x80
    pop ax
    ret

sweep_green:
    xor si, si
.l:
    mov ax, si
    mov dl, 10                      ; Bright Green
    call draw_bar
    mov al, [bars + si]
    call play_bar_tone
    call short_delay
    inc si
    cmp si, [num_bars]
    jb .l
    mov ah, SYS_STOP_TONE
    int 0x80
    ret

; -----------------------------------------------------------------------------
; init_bars / shuffle_bars (Fisher-Yates)
; -----------------------------------------------------------------------------
init_bars:
    xor si, si
    cmp word [num_bars], MANUAL_BARS
    je .manual_init
.auto_l:
    mov ax, si
    shl ax, 1
    add ax, 10                      ; Heights: 10, 12, 14, ..., 168 (80 bars)
    mov [bars + si], al
    inc si
    cmp si, [num_bars]
    jb .auto_l
    ret
.manual_init:
    mov ax, si
    mov bx, 10
    mul bx
    add ax, 18                      ; Heights: 18, 28, 38, ..., 168 (16 bars)
    mov [bars + si], al
    inc si
    cmp si, [num_bars]
    jb .manual_init
    ret

shuffle_bars:
    mov si, [num_bars]
    dec si
.l:
    mov ah, SYS_RANDOM
    int 0x80
    xor dx, dx
    mov bx, si
    inc bx
    div bx                          ; DX = 0..si
    mov di, dx
    mov al, [bars + si]
    mov ah, [bars + di]
    mov [bars + si], ah
    mov [bars + di], al
    dec si
    jnz .l
    ret

; -----------------------------------------------------------------------------
; redraw_all: Clear VGA screen, draw header text, draw all active bars
; -----------------------------------------------------------------------------
redraw_all:
    push es
    mov ax, VGA_SEG
    mov es, ax
    xor di, di
    xor ax, ax
    mov cx, 32000                   ; 320*200 / 2 words
    cld
    rep stosw
    pop es

    ; Print header Row 0 via BIOS INT 10h teletype (works in Mode 13h!)
    mov ah, 0x02
    xor bh, bh
    xor dx, dx
    int 0x10
    mov si, hdr_msg
.p_l:
    lodsb
    test al, al
    jz .status
    mov ah, 0x0E
    mov bl, 14                      ; Yellow
    int 0x10
    jmp .p_l

.status:
    call draw_status_line

.bars:
    xor si, si
.b_l:
    mov ax, si
    mov dl, 11                      ; Cyan
    call draw_bar
    inc si
    cmp si, [num_bars]
    jb .b_l
    ret

; -----------------------------------------------------------------------------
; draw_status_line: Clear pixel rows 8..15 and render Row 1 AUTO / STEP status
; -----------------------------------------------------------------------------
draw_status_line:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es

    mov ax, VGA_SEG
    mov es, ax
    mov di, 8 * 320
    xor ax, ax
    mov cx, (8 * 320) / 2
    cld
    rep stosw

    mov ah, 0x02
    xor bh, bh
    mov dh, 1
    xor dl, dl
    int 0x10

    cmp byte [manual_mode], 1
    je .show_step
    mov si, mode_auto_msg
    mov bl, 11                      ; Bright Cyan
    jmp .print_mode
.show_step:
    mov si, mode_step_msg
    mov bl, 10                      ; Bright Green
.print_mode:
    lodsb
    test al, al
    jz .mode_done
    mov ah, 0x0E
    int 0x10
    jmp .print_mode
.mode_done:
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; draw_bar: Draw bar index AX (0..num_bars-1) with color DL (clears above bar)
; -----------------------------------------------------------------------------
draw_bar:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es

    mov si, ax                      ; SI = bar index
    mov bl, [bars + si]             ; BL = bar height (10..168)
    xor bh, bh
    mov [bar_col], dl

    ; X coordinate = index * bar_stride
    mov ax, si
    mul word [bar_stride]
    mov [bar_x], ax

    ; Top of bar Y = 198 - height; clear from Y=16 down to top-1
    mov ax, 198
    sub ax, bx
    mov [bar_top], ax

    mov ax, VGA_SEG
    mov es, ax
    cld

    ; Loop Y from 16 to 198
    mov bx, 16
.y_loop:
    ; Offset = Y * 320 + bar_x
    mov ax, bx
    mov dx, 320
    mul dx
    add ax, [bar_x]
    mov di, ax

    mov al, 0                       ; Black background above bar
    cmp bx, [bar_top]
    jb .plot_row
    mov al, [bar_col]
.plot_row:
    mov cx, [bar_width]
    rep stosb

    inc bx
    cmp bx, 199
    jb .y_loop

    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

hdr_msg:       db '1:Bub 2:Ins 3:Sel 4:Mrg R:Shuf ESC:Out', 0
mode_auto_msg: db 'Mode: AUTO (80)  [M] Step Mode         ', 0
mode_step_msg: db 'Mode: STEP (16)  [SPACE] Next [M] Auto ', 0
num_bars:      dw AUTO_BARS
bar_stride:    dw 4
bar_width:     dw 3
bar_x:         dw 0
bar_col:       db 11
bar_top:       dw 0
abort_flag:    db 0
manual_mode:   db 0
mg_width:      dw 0
mg_left:       dw 0
mg_mid:        dw 0
mg_right:      dw 0
bars:          times MAX_BARS db 0
merge_buf:     times MAX_BARS db 0
