; =============================================================================
; AsmOS Loadable App 2: Brick Breaker Arcade — 3 Progressive Levels
; (Loaded at 0x2000:0x0000)
; =============================================================================

[BITS 16]
[ORG 0x0000]

%include "include/syscalls.inc"

BRICK_ROWS  equ 5
BRICK_COLS  equ 12
BRICK_W     equ 6
PAD_Y       equ 21
MAX_LEVEL   equ 3

start:
    push ds
    push es
    mov ax, cs
    mov ds, ax
    mov es, ax

.new_game:
    mov word [score], 0
    mov word [lives], 3
    mov byte [level], 1

.load_level:
    mov ah, SYS_CLEAR_SCREEN
    mov bl, 0x07
    int 0x80

    ; Playfield border (rows 2..23, cols 2..77)
    mov ah, SYS_DRAW_BOX
    mov dh, 2
    mov dl, 2
    mov ch, 22
    mov cl, 76
    mov bl, 0x0B
    int 0x80

    mov ah, SYS_PRINT_STR_AT
    mov si, str_hdr
    mov dh, 0
    mov dl, 2
    mov bl, 0x0E
    int 0x80

    ; Set paddle width by level: L1=11, L2=9, L3=7
    mov al, [level]
    cmp al, 1
    je .l1_cfg
    cmp al, 2
    je .l2_cfg
    mov byte [pad_w], 7
    mov si, lvl3_map
    jmp .copy_map
.l1_cfg:
    mov byte [pad_w], 11
    mov si, lvl1_map
    jmp .copy_map
.l2_cfg:
    mov byte [pad_w], 9
    mov si, lvl2_map

.copy_map:
    mov di, bricks
    mov cx, BRICK_ROWS * BRICK_COLS
    xor bx, bx                      ; count live bricks
    cld
.cpy_l:
    lodsb
    stosb
    test al, al
    jz .not_alive
    inc bx
.not_alive:
    loop .cpy_l
    mov [bricks_left], bx

    call draw_all_bricks

.reset_ball:
    mov byte [pad_x], 35
    mov byte [ball_x], 40
    mov byte [ball_y], 19
    mov byte [ball_vx], 1
    mov byte [ball_vy], -1

    call draw_paddle
    call draw_ball
    call draw_hud

    ; Short ready pause
    mov ah, SYS_DELAY_TICKS
    mov cx, 8
    int 0x80

.game_loop:
    mov ah, SYS_DELAY_TICKS
    mov cx, 1
    int 0x80

.poll_k:
    mov ah, SYS_POLL_KEY
    int 0x80
    test ax, ax
    jz .step_ball

    cmp ah, KEY_ESC
    je .exit_app
    cmp ah, KEY_LEFT
    je .pad_left
    cmp al, 'a'
    je .pad_left
    cmp al, 'A'
    je .pad_left
    cmp ah, KEY_RIGHT
    je .pad_right
    cmp al, 'd'
    je .pad_right
    cmp al, 'D'
    je .pad_right
    cmp al, 'n'
    je .next_level
    cmp al, 'N'
    je .next_level
    jmp .poll_k

.pad_left:
    call erase_paddle
    cmp byte [pad_x], 6
    jb .clamp_l
    sub byte [pad_x], 4
    jmp .draw_p
.clamp_l:
    mov byte [pad_x], 3
    jmp .draw_p

.pad_right:
    call erase_paddle
    mov al, 77
    sub al, [pad_w]                 ; max valid pad_x
    mov bl, [pad_x]
    add bl, 4
    cmp bl, al
    ja .clamp_r
    mov [pad_x], bl
    jmp .draw_p
.clamp_r:
    mov [pad_x], al
.draw_p:
    call draw_paddle
    jmp .poll_k

.step_ball:
    ; Erase old ball
    mov dh, [ball_y]
    mov dl, [ball_x]
    mov al, ' '
    mov bl, 0x07
    mov ah, SYS_PUT_CHAR_AT
    int 0x80

    ; Move ball
    mov al, [ball_x]
    add al, [ball_vx]
    mov [ball_x], al
    mov al, [ball_y]
    add al, [ball_vy]
    mov [ball_y], al

    ; Left/Right wall bounce (cols 3..76)
    cmp byte [ball_x], 3
    ja .chk_rwall
    mov byte [ball_x], 3
    neg byte [ball_vx]
    call beep_wall
.chk_rwall:
    cmp byte [ball_x], 76
    jb .chk_top
    mov byte [ball_x], 76
    neg byte [ball_vx]
    call beep_wall

    ; Top wall bounce (row 3)
.chk_top:
    cmp byte [ball_y], 3
    ja .chk_brick
    mov byte [ball_y], 3
    neg byte [ball_vy]
    call beep_wall

    ; Brick collision (rows 4..8, cols 4..75)
.chk_brick:
    mov al, [ball_y]
    cmp al, 4
    jb .chk_paddle
    cmp al, 4 + BRICK_ROWS - 1
    ja .chk_paddle
    mov bl, [ball_x]
    cmp bl, 4
    jb .chk_paddle
    cmp bl, 75
    ja .chk_paddle

    sub al, 4
    mov [tmp_r], al
    mov al, bl
    sub al, 4
    xor ah, ah
    mov cl, BRICK_W
    div cl
    mov [tmp_c], al

    mov al, [tmp_r]
    mov cl, BRICK_COLS
    mul cl
    xor bh, bh
    mov bl, [tmp_c]
    add ax, bx
    mov si, ax
    cmp byte [bricks + si], 0
    je .chk_paddle

    ; Destroy brick!
    mov byte [bricks + si], 0
    call erase_brick_rc
    neg byte [ball_vy]
    add word [score], 10
    dec word [bricks_left]
    call draw_hud

    mov al, 5
    sub al, [tmp_r]
    xor ah, ah
    mov bx, 120
    mul bx
    add ax, 400
    mov bx, ax
    mov ah, SYS_PLAY_TONE
    int 0x80
    mov ah, SYS_DELAY_TICKS
    mov cx, 1
    int 0x80
    mov ah, SYS_STOP_TONE
    int 0x80

    cmp word [bricks_left], 0
    je .next_level

.chk_paddle:
    cmp byte [ball_y], PAD_Y
    jne .chk_miss
    mov al, [ball_x]
    mov bl, [pad_x]
    cmp al, bl
    jb .chk_miss
    add bl, [pad_w]
    cmp al, bl
    jae .chk_miss

    mov byte [ball_y], PAD_Y - 1
    mov byte [ball_vy], -1
    mov al, [ball_x]
    sub al, [pad_x]
    mov bl, [pad_w]
    shr bl, 1
    cmp al, bl
    jb .go_left
    mov byte [ball_vx], 1
    jmp .pad_snd
.go_left:
    mov byte [ball_vx], -1
.pad_snd:
    mov ah, SYS_PLAY_TONE
    mov bx, 520
    int 0x80
    mov ah, SYS_DELAY_TICKS
    mov cx, 1
    int 0x80
    mov ah, SYS_STOP_TONE
    int 0x80
    jmp .draw_frame

.chk_miss:
    cmp byte [ball_y], 22
    jbe .draw_frame

    call erase_paddle
    dec word [lives]
    call draw_hud

    mov ah, SYS_PLAY_TONE
    mov bx, 200
    int 0x80
    mov ah, SYS_DELAY_TICKS
    mov cx, 4
    int 0x80
    mov ah, SYS_STOP_TONE
    int 0x80

    cmp word [lives], 0
    je .game_over
    jmp .reset_ball

.draw_frame:
    call draw_paddle
    call draw_ball
    jmp .game_loop

.next_level:
    call play_level_fanfare
    cmp byte [level], MAX_LEVEL
    jae .victory
    inc byte [level]

    ; Show brief Level Clear banner
    mov ah, SYS_DRAW_BOX
    mov dh, 11
    mov dl, 24
    mov ch, 5
    mov cl, 32
    mov bl, 0x2F
    int 0x80
    mov ah, SYS_PRINT_STR_AT
    mov si, str_next_lvl
    mov dh, 13
    mov dl, 28
    mov bl, 0x2E
    int 0x80
    mov ah, SYS_DELAY_TICKS
    mov cx, 18
    int 0x80
    jmp .load_level

.victory:
    mov si, str_win
    mov bl, 0x2F
    jmp .end_dialog

.game_over:
    mov si, str_over
    mov bl, 0x4F

.end_dialog:
    push si
    push bx
    mov ah, SYS_DRAW_BOX
    mov dh, 10
    mov dl, 20
    mov ch, 7
    mov cl, 40
    int 0x80
    pop bx
    pop si

    mov ah, SYS_PRINT_STR_AT
    mov dh, 12
    mov dl, 28
    int 0x80

    mov ah, SYS_PRINT_STR_AT
    mov si, str_retry
    mov dh, 14
    mov dl, 26
    int 0x80

.end_wait:
    mov ah, SYS_GET_KEY
    int 0x80
    cmp ah, KEY_ESC
    je .exit_app
    cmp al, 'r'
    je .new_game
    cmp al, 'R'
    je .new_game
    jmp .end_wait

.exit_app:
    mov ah, SYS_STOP_TONE
    int 0x80
    pop es
    pop ds
    retf

; -----------------------------------------------------------------------------
; Helpers
; -----------------------------------------------------------------------------
beep_wall:
    mov ah, SYS_PLAY_TONE
    mov bx, 380
    int 0x80
    mov ah, SYS_DELAY_TICKS
    mov cx, 1
    int 0x80
    mov ah, SYS_STOP_TONE
    int 0x80
    ret

play_level_fanfare:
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
    ret

draw_hud:
    xor bh, bh
    mov bl, [level]
    mov ah, SYS_PRINT_DEC_AT
    mov dh, 0
    mov dl, 20
    mov cl, 0x0B
    int 0x80

    mov ah, SYS_PRINT_DEC_AT
    mov bx, [score]
    mov dh, 0
    mov dl, 33
    mov cl, 0x0A
    int 0x80

    mov ah, SYS_PRINT_DEC_AT
    mov bx, [lives]
    mov dh, 0
    mov dl, 48
    mov cl, 0x0C
    int 0x80
    ret

draw_paddle:
    mov dh, PAD_Y
    mov dl, [pad_x]
    xor ch, ch
    mov cl, [pad_w]
    mov al, 0xDF
    mov bl, 0x0B
.l:
    mov ah, SYS_PUT_CHAR_AT
    int 0x80
    inc dl
    loop .l
    ret

erase_paddle:
    mov dh, PAD_Y
    mov dl, [pad_x]
    xor ch, ch
    mov cl, [pad_w]
    mov al, ' '
    mov bl, 0x07
.l:
    mov ah, SYS_PUT_CHAR_AT
    int 0x80
    inc dl
    loop .l
    ret

draw_ball:
    mov dh, [ball_y]
    mov dl, [ball_x]
    mov al, 0x07
    mov bl, 0x0F
    mov ah, SYS_PUT_CHAR_AT
    int 0x80
    ret

draw_all_bricks:
    mov byte [tmp_r], 0
.r_loop:
    mov byte [tmp_c], 0
.c_loop:
    mov al, [tmp_r]
    mov cl, BRICK_COLS
    mul cl
    xor bh, bh
    mov bl, [tmp_c]
    add ax, bx
    mov si, ax
    cmp byte [bricks + si], 0
    je .skip_brick

    xor bh, bh
    mov bl, [tmp_r]
    mov bl, [row_colors + bx]
    mov dh, [tmp_r]
    add dh, 4
    mov al, [tmp_c]
    mov cl, BRICK_W
    mul cl
    add al, 4
    mov dl, al

    mov cx, BRICK_W - 1
    mov al, 0xDB
.b_l:
    mov ah, SYS_PUT_CHAR_AT
    int 0x80
    inc dl
    loop .b_l

.skip_brick:
    inc byte [tmp_c]
    cmp byte [tmp_c], BRICK_COLS
    jb .c_loop
    inc byte [tmp_r]
    cmp byte [tmp_r], BRICK_ROWS
    jb .r_loop
    ret

erase_brick_rc:
    mov dh, [tmp_r]
    add dh, 4
    mov al, [tmp_c]
    mov cl, BRICK_W
    mul cl
    add al, 4
    mov dl, al
    mov cx, BRICK_W - 1
    mov al, ' '
    mov bl, 0x07
.l:
    mov ah, SYS_PUT_CHAR_AT
    int 0x80
    inc dl
    loop .l
    ret

; Data
str_hdr:      db 'BRICK BREAKER | Lvl:  /3 | Score:      | Lives:   | [A/D] [N]Next [ESC]', 0
str_over:     db '      GAME OVER!        ', 0
str_win:      db ' ALL 3 LEVELS CLEARED!! ', 0
str_next_lvl: db 'LEVEL CLEARED! Next...', 0
str_retry:    db '[R] Play Again   [ESC] Exit', 0
row_colors:   db 0x0C, 0x0E, 0x0A, 0x0B, 0x0D

; Level 1: Classic 3-row wall (36 bricks, wide paddle)
lvl1_map:
    db 1,1,1,1,1,1,1,1,1,1,1,1
    db 1,1,1,1,1,1,1,1,1,1,1,1
    db 1,1,1,1,1,1,1,1,1,1,1,1
    db 0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0

; Level 2: Checkerboard Fortress (30 bricks, medium paddle)
lvl2_map:
    db 1,0,1,0,1,0,1,0,1,0,1,0
    db 0,1,0,1,0,1,0,1,0,1,0,1
    db 1,0,1,0,1,0,1,0,1,0,1,0
    db 0,1,0,1,0,1,0,1,0,1,0,1
    db 1,0,1,0,1,0,1,0,1,0,1,0

; Level 3: Full 5-Row Citadel (60 bricks, narrow paddle)
lvl3_map:
    db 1,1,1,1,1,1,1,1,1,1,1,1
    db 1,1,1,1,1,1,1,1,1,1,1,1
    db 1,1,1,1,1,1,1,1,1,1,1,1
    db 1,1,1,1,1,1,1,1,1,1,1,1
    db 1,1,1,1,1,1,1,1,1,1,1,1

score:        dw 0
lives:        dw 3
level:        db 1
pad_w:        db 11
bricks_left:  dw 0
pad_x:        db 35
ball_x:       db 40
ball_y:       db 19
ball_vx:      db 1
ball_vy:      db -1
tmp_r:        db 0
tmp_c:        db 0
bricks:       times (BRICK_ROWS * BRICK_COLS) db 1
