; =============================================================================
; AsmOS Loadable App 5: First-Person 3D Raycaster Maze Engine (VGA Mode 13h)
; =============================================================================
; Wolfenstein-style 3D corridor renderer in 320x200 256-color VGA Mode 13h.
; Uses 8.8 fixed-point coordinates, 256-entry sin/cos lookup table,
; distance-shaded vertical wall slices, and a live 2D mini-map overlay.
; Controls: W/S or Up/Down = Move, A/D or Left/Right = Turn, M = Map, 1-3 = Level, ESC = Exit
; Reach the bright GREEN Goal Pillar to advance through all 3 maze levels!
; =============================================================================

[BITS 16]
[ORG 0x0000]

%include "include/syscalls.inc"

VGA_SEG     equ 0xA000
MAP_W       equ 16
MAP_H       equ 16

start:
    push ds
    push es
    mov ax, cs
    mov ds, ax
    mov es, ax

    ; Enter VGA Mode 13h (320x200x256)
    mov ah, SYS_SET_VGA13
    int 0x80

    ; Start at Level 1
    mov byte [cur_level], 0
    mov byte [show_map], 1
    call load_maze_level

.frame_loop:
    call render_3d
    cmp byte [show_map], 1
    jne .skip_map
    call draw_minimap
.skip_map:
    call draw_level_hud

    ; Wait for key
    mov ah, SYS_GET_KEY
    int 0x80

    cmp ah, KEY_ESC
    je .exit_app
    cmp al, 'm'
    je .toggle_map
    cmp al, 'M'
    je .toggle_map
    cmp al, '1'
    je .set_l1
    cmp al, '2'
    je .set_l2
    cmp al, '3'
    je .set_l3
    cmp ah, KEY_LEFT
    je .turn_left
    cmp al, 'a'
    je .turn_left
    cmp al, 'A'
    je .turn_left
    cmp ah, KEY_RIGHT
    je .turn_right
    cmp al, 'd'
    je .turn_right
    cmp al, 'D'
    je .turn_right
    cmp ah, KEY_UP
    je .move_fwd
    cmp al, 'w'
    je .move_fwd
    cmp al, 'W'
    je .move_fwd
    cmp ah, KEY_DOWN
    je .move_back
    cmp al, 's'
    je .move_back
    cmp al, 'S'
    je .move_back
    jmp .frame_loop

.toggle_map:
    xor byte [show_map], 1
    jmp .frame_loop

.set_l1:
    mov byte [cur_level], 0
    call load_maze_level
    jmp .frame_loop
.set_l2:
    mov byte [cur_level], 1
    call load_maze_level
    jmp .frame_loop
.set_l3:
    mov byte [cur_level], 2
    call load_maze_level
    jmp .frame_loop

.turn_left:
    sub byte [pa], 6
    jmp .frame_loop

.turn_right:
    add byte [pa], 6
    jmp .frame_loop

.move_fwd:
    mov bl, [pa]
    call get_cos                    ; AX = cos(pa) (-127..127)
    sar ax, 1                       ; step ~ 0.25 tile
    add ax, [px]
    mov [try_x], ax

    mov bl, [pa]
    call get_sin
    sar ax, 1
    add ax, [py]
    mov [try_y], ax
    call try_move
    jmp .frame_loop

.move_back:
    mov bl, [pa]
    call get_cos
    sar ax, 1
    neg ax
    add ax, [px]
    mov [try_x], ax

    mov bl, [pa]
    call get_sin
    sar ax, 1
    neg ax
    add ax, [py]
    mov [try_y], ax
    call try_move
    jmp .frame_loop

.exit_app:
    mov ah, SYS_SET_TEXT03
    int 0x80
    pop es
    pop ds
    retf

; -----------------------------------------------------------------------------
; load_maze_level: Point [maze_ptr] to active level and reset player spawn
; -----------------------------------------------------------------------------
load_maze_level:
    xor bh, bh
    mov bl, [cur_level]
    shl bx, 1
    mov ax, [maze_levels + bx]
    mov [maze_ptr], ax
    mov word [px], 0x0180           ; Tile (1.5, 1.5) — open in all 3 levels
    mov word [py], 0x0180
    mov byte [pa], 16
    ret

; -----------------------------------------------------------------------------
; draw_level_hud: Print "LVL X/3" in top-right corner of VGA Mode 13h screen
; -----------------------------------------------------------------------------
draw_level_hud:
    push ax
    push bx
    push dx
    push si
    mov ah, 0x02
    xor bh, bh
    mov dh, 0
    mov dl, 32
    int 0x10
    mov si, str_lvl_hud
.l:
    lodsb
    test al, al
    jz .num
    mov ah, 0x0E
    mov bl, 14
    int 0x10
    jmp .l
.num:
    mov al, [cur_level]
    add al, '1'
    mov ah, 0x0E
    mov bl, 10
    int 0x10
    mov al, '/'
    mov bl, 14
    int 0x10
    mov al, '3'
    int 0x10
    pop si
    pop dx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; try_move: Move player to (try_x, try_y); if cell==3 (Goal), advance level!
; -----------------------------------------------------------------------------
try_move:
    mov ax, [try_x]
    mov bl, ah                      ; tile X = high byte
    mov ax, [try_y]
    mov bh, ah                      ; tile Y = high byte
    call get_map_cell
    cmp al, 3                       ; Touched Green Goal Pillar!
    je .goal_reached
    test al, al
    jnz .blocked
    mov ax, [try_x]
    mov [px], ax
    mov ax, [try_y]
    mov [py], ax
.blocked:
    ret

.goal_reached:
    ; Celebratory 3-note level-clear chime
    mov ah, SYS_PLAY_TONE
    mov bx, 523
    int 0x80
    mov ah, SYS_DELAY_TICKS
    mov cx, 2
    int 0x80
    mov ah, SYS_PLAY_TONE
    mov bx, 659
    int 0x80
    mov ah, SYS_DELAY_TICKS
    mov cx, 2
    int 0x80
    mov ah, SYS_PLAY_TONE
    mov bx, 784
    int 0x80
    mov ah, SYS_DELAY_TICKS
    mov cx, 3
    int 0x80
    mov ah, SYS_STOP_TONE
    int 0x80

    ; Advance level 0 -> 1 -> 2 -> 0
    inc byte [cur_level]
    cmp byte [cur_level], 3
    jb .lvl_ok
    mov byte [cur_level], 0
.lvl_ok:
    call load_maze_level
    ret

; -----------------------------------------------------------------------------
; get_map_cell: BL=tileX (0..15), BH=tileY (0..15) -> AL = cell value
; -----------------------------------------------------------------------------
get_map_cell:
    push bx
    push si
    and bl, 0x0F
    and bh, 0x0F
    mov al, bh
    shl al, 4
    or al, bl
    xor ah, ah
    mov si, [maze_ptr]
    add si, ax
    mov al, [si]
    pop si
    pop bx
    ret

; -----------------------------------------------------------------------------
; get_sin / get_cos: BL = angle (0..255) -> AX = signed (-127..127)
; -----------------------------------------------------------------------------
get_sin:
    xor bh, bh
    mov al, [sin_tbl + bx]
    cbw
    ret

get_cos:
    add bl, 64                      ; cos(a) = sin(a + 90 deg)
    xor bh, bh
    mov al, [sin_tbl + bx]
    cbw
    ret

; =============================================================================
; 3D Raycasting Renderer (160 double-wide columns = 320px)
; =============================================================================
render_3d:
    mov ax, VGA_SEG
    mov es, ax

    mov word [col_idx], 0
.col_loop:
    ; ray_angle = pa - 32 + (col_idx * 64) / 160  (~ col_idx * 2 / 5)
    mov ax, [col_idx]
    shl ax, 1
    xor dx, dx
    mov bx, 5
    div bx                          ; AX = 0..63
    add al, [pa]
    sub al, 32
    mov [ray_a], al

    ; Compute ray step dx = cos(ray_a) >> 2, dy = sin(ray_a) >> 2 (~1/8 tile)
    mov bl, [ray_a]
    call get_cos
    sar ax, 2
    mov [ray_dx], ax

    mov bl, [ray_a]
    call get_sin
    sar ax, 2
    mov [ray_dy], ax

    ; Start ray at player pos
    mov ax, [px]
    mov [ray_x], ax
    mov ax, [py]
    mov [ray_y], ax

    ; March up to 64 steps
    mov cx, 1
    mov byte [hit_type], 1
.march:
    mov ax, [ray_x]
    add ax, [ray_dx]
    mov [ray_x], ax
    mov bl, ah

    mov ax, [ray_y]
    add ax, [ray_dy]
    mov [ray_y], ax
    mov bh, ah

    call get_map_cell
    test al, al
    jnz .hit

    inc cx
    cmp cx, 64
    jb .march
    mov byte [hit_type], 0

.hit:
    mov [hit_type], al
    mov [hit_dist], cx

    ; Compute wall half-height = min(98, 700 / hit_dist)
    cmp byte [hit_type], 0
    je .no_wall
    mov ax, 700
    xor dx, dx
    mov bx, [hit_dist]
    div bx
    cmp ax, 98
    jbe .h_ok
    mov ax, 98
.h_ok:
    mov [half_h], ax
    jmp .pick_col
.no_wall:
    mov word [half_h], 0

.pick_col:
    ; Pick wall color based on hit_type & distance shading
    mov al, [hit_type]
    mov bl, 9                       ; Default Bright Blue
    cmp al, 2
    jne .not_t2
    mov bl, 12                      ; Bright Red
    jmp .shade
.not_t2:
    cmp al, 3
    jne .shade
    mov bl, 10                      ; Bright Green (Goal!)
.shade:
    ; Darken if far (dist > 22)
    cmp word [hit_dist], 22
    jbe .col_set
    sub bl, 8                       ; Standard EGA darker variant (1, 4, 2)
.col_set:
    mov [wall_col], bl

    ; Compute y_top = 100 - half_h, y_bot = 100 + half_h
    mov ax, 100
    sub ax, [half_h]
    mov [y_top], ax
    mov ax, 100
    add ax, [half_h]
    mov [y_bot], ax

    ; Draw 2-pixel-wide vertical strip at X = col_idx * 2
    mov di, [col_idx]
    shl di, 1                       ; DI = starting X in row 0
    xor cx, cx                      ; Y = 0..199
.y_draw:
    mov al, 17                      ; Ceiling dark blue-gray
    cmp cx, [y_top]
    jb .put2
    cmp cx, [y_bot]
    ja .is_floor
    mov al, [wall_col]
    jmp .put2
.is_floor:
    mov al, 20                      ; Floor dark gray
.put2:
    mov [es:di], al
    mov [es:di + 1], al
    add di, 320
    inc cx
    cmp cx, 200
    jb .y_draw

    inc word [col_idx]
    cmp word [col_idx], 160
    jb .col_loop
    ret

; =============================================================================
; 2D Mini-Map Overlay (top-left, 3x3 pixels per tile = 48x48 px)
; =============================================================================
draw_minimap:
    mov ax, VGA_SEG
    mov es, ax

    xor bp, bp                      ; map Y = 0..15
.my:
    xor si, si                      ; map X = 0..15
.mx:
    mov bx, bp
    shl bx, 4
    add bx, si
    push si
    mov si, [maze_ptr]
    mov al, [si + bx]
    pop si
    mov dl, 0                       ; Empty = black
    cmp al, 1
    jne .m2
    mov dl, 9
    jmp .mpix
.m2:
    cmp al, 2
    jne .m3
    mov dl, 12
    jmp .mpix
.m3:
    cmp al, 3
    jne .mpix
    mov dl, 10
.mpix:
    push dx                         ; Preserve wall color in DL across mul!
    ; Screen pos: (4 + si*3, 4 + bp*3)
    mov ax, bp
    mov bx, 3
    mul bx
    add ax, 4
    mov bx, 320
    mul bx
    mov di, ax
    mov ax, si
    mov bx, 3
    mul bx
    add ax, 4
    add di, ax
    pop dx

    mov al, dl
    mov [es:di], al
    mov [es:di + 1], al
    mov [es:di + 320], al
    mov [es:di + 321], al

    inc si
    cmp si, MAP_W
    jb .mx
    inc bp
    cmp bp, MAP_H
    jb .my

    ; Draw player yellow dot
    mov ax, [py]
    mov al, ah
    xor ah, ah
    mov bx, 3
    mul bx
    add ax, 4
    mov bx, 320
    mul bx
    mov di, ax
    mov ax, [px]
    mov al, ah
    xor ah, ah
    mov bx, 3
    mul bx
    add ax, 4
    add di, ax

    mov al, 14                      ; Bright Yellow
    mov [es:di], al
    mov [es:di + 1], al
    mov [es:di + 320], al
    mov [es:di + 321], al
    ret

; =============================================================================
; Data: Variables, 16x16 Maze Map & 256-Entry Signed Sine Table (-127..127)
; =============================================================================
px:          dw 0
py:          dw 0
pa:          db 0
cur_level:   db 0
maze_ptr:    dw maze_lvl1
show_map:    db 1
str_lvl_hud: db 'LVL ', 0
maze_levels: dw maze_lvl1, maze_lvl2, maze_lvl3
try_x:    dw 0
try_y:    dw 0
col_idx:  dw 0
ray_a:    db 0
ray_dx:   dw 0
ray_dy:   dw 0
ray_x:    dw 0
ray_y:    dw 0
hit_type: db 0
hit_dist: dw 1
half_h:   dw 0
wall_col: db 9
y_top:    dw 0
y_bot:    dw 0

; 1 = Blue Stone, 2 = Red Brick, 3 = Green Goal Pillar, 0 = Open Space
; Level 1: Open Courtyard
maze_lvl1:
    db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
    db 1,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1
    db 1,0,0,0,0,0,1,0,2,2,0,0,2,0,0,1
    db 1,0,0,2,2,0,0,0,0,0,0,0,2,0,0,1
    db 1,0,0,2,0,0,0,0,0,0,0,0,0,0,0,1
    db 1,0,0,0,0,0,1,0,0,1,1,0,0,0,0,1
    db 1,1,1,0,1,1,1,0,0,1,0,0,0,2,0,1
    db 1,0,0,0,0,0,0,0,0,0,0,0,0,2,0,1
    db 1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1
    db 1,0,2,0,0,2,0,0,1,0,0,0,0,0,0,1
    db 1,0,2,0,0,2,0,0,1,0,0,1,1,1,0,1
    db 1,0,0,0,0,0,0,0,1,0,0,0,0,1,0,1
    db 1,0,0,0,0,0,0,0,0,0,0,3,0,0,0,1
    db 1,0,1,1,0,0,1,1,0,0,0,0,0,0,0,1
    db 1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1
    db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

; Level 2: Twin Corridors
maze_lvl2:
    db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
    db 1,0,0,0,1,0,0,0,0,0,2,0,0,0,0,1
    db 1,0,2,0,1,0,2,2,2,0,2,0,1,1,0,1
    db 1,0,2,0,0,0,0,0,2,0,0,0,0,1,0,1
    db 1,0,2,2,2,1,1,0,2,2,2,1,0,1,0,1
    db 1,0,0,0,0,0,1,0,0,0,0,1,0,0,0,1
    db 1,1,1,1,2,0,1,1,1,0,1,1,2,2,0,1
    db 1,0,0,0,2,0,0,0,0,0,0,0,0,2,0,1
    db 1,0,1,0,2,2,2,1,1,1,2,0,0,2,0,1
    db 1,0,1,0,0,0,0,0,0,1,2,0,1,1,0,1
    db 1,0,1,1,1,2,2,0,0,1,0,0,0,0,0,1
    db 1,0,0,0,0,0,2,0,0,0,0,2,2,1,0,1
    db 1,2,2,1,1,0,2,2,1,1,0,2,0,0,0,1
    db 1,0,0,0,1,0,0,0,0,1,0,0,0,3,0,1
    db 1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1
    db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

; Level 3: The Spiral Citadel
maze_lvl3:
    db 2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2
    db 2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2
    db 2,0,1,1,1,1,1,1,1,1,1,1,1,1,0,2
    db 2,0,1,0,0,0,0,0,0,0,0,0,0,1,0,2
    db 2,0,1,0,2,2,2,2,2,2,2,2,0,1,0,2
    db 2,0,1,0,2,0,0,0,0,0,0,2,0,1,0,2
    db 2,0,1,0,2,0,1,1,1,1,0,2,0,1,0,2
    db 2,0,1,0,2,0,1,3,0,1,0,2,0,1,0,2
    db 2,0,1,0,2,0,1,0,0,1,0,2,0,1,0,2
    db 2,0,1,0,2,0,1,1,0,1,0,2,0,1,0,2
    db 2,0,1,0,2,0,0,0,0,0,0,2,0,1,0,2
    db 2,0,1,0,2,2,2,2,2,0,2,2,0,1,0,2
    db 2,0,1,0,0,0,0,0,0,0,0,0,0,1,0,2
    db 2,0,1,1,1,1,1,1,1,1,1,1,0,1,0,2
    db 2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2
    db 2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2

; 256-entry signed sin(i * 2*pi / 256) * 127
sin_tbl:
    db   0,   3,   6,   9,  12,  16,  19,  22,  25,  28,  31,  34,  37,  40,  43,  46
    db  49,  51,  54,  57,  60,  63,  65,  68,  71,  73,  76,  78,  81,  83,  85,  88
    db  90,  92,  94,  96,  98, 100, 102, 104, 106, 107, 109, 111, 112, 113, 115, 116
    db 117, 118, 120, 121, 122, 122, 123, 124, 125, 125, 126, 126, 126, 127, 127, 127
    db 127, 127, 127, 127, 126, 126, 126, 125, 125, 124, 123, 122, 122, 121, 120, 118
    db 117, 116, 115, 113, 112, 111, 109, 107, 106, 104, 102, 100,  98,  96,  94,  92
    db  90,  88,  85,  83,  81,  78,  76,  73,  71,  68,  65,  63,  60,  57,  54,  51
    db  49,  46,  43,  40,  37,  34,  31,  28,  25,  22,  19,  16,  12,   9,   6,   3
    db   0,  -3,  -6,  -9, -12, -16, -19, -22, -25, -28, -31, -34, -37, -40, -43, -46
    db -49, -51, -54, -57, -60, -63, -65, -68, -71, -73, -76, -78, -81, -83, -85, -88
    db -90, -92, -94, -96, -98,-100,-102,-104,-106,-107,-109,-111,-112,-113,-115,-116
    db-117,-118,-120,-121,-122,-122,-123,-124,-125,-125,-126,-126,-126,-127,-127,-127
    db-127,-127,-127,-127,-126,-126,-126,-125,-125,-124,-123,-122,-122,-121,-120,-118
    db-117,-116,-115,-113,-112,-111,-109,-107,-106,-104,-102,-100, -98, -96, -94, -92
    db -90, -88, -85, -83, -81, -78, -76, -73, -71, -68, -65, -63, -60, -57, -54, -51
    db -49, -46, -43, -40, -37, -34, -31, -28, -25, -22, -19, -16, -12,  -9,  -6,  -3
