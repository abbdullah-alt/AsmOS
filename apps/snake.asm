; =============================================================================
; AsmOS Loadable App 1: Snake Arcade (Loaded at 0x2000:0x0000)
; =============================================================================

[BITS 16]
[ORG 0x0000]

%include "include/syscalls.inc"

MAX_LEN equ 200

start:
    push ds
    push es
    mov ax, cs
    mov ds, ax
    mov es, ax

    mov word [best_score], 0

.new_game:
    mov ah, SYS_CLEAR_SCREEN
    mov bl, 0x07
    int 0x80

    ; Draw playfield border (row 2..23, col 2..77)
    mov ah, SYS_DRAW_BOX
    mov dh, 2
    mov dl, 2
    mov ch, 22
    mov cl, 76
    mov bl, 0x0B
    int 0x80

    ; Header
    mov ah, SYS_PRINT_STR_AT
    mov si, str_hdr
    mov dh, 0
    mov dl, 2
    mov bl, 0x0E
    int 0x80

    ; Init snake at center (col 40, row 12), length 4, moving right
    mov word [score], 0
    mov word [snk_len], 4
    mov byte [grow_pending], 0
    mov byte [dir_x], 1
    mov byte [dir_y], 0

    mov byte [snk_x + 0], 40
    mov byte [snk_y + 0], 12
    mov byte [snk_x + 1], 39
    mov byte [snk_y + 1], 12
    mov byte [snk_x + 2], 38
    mov byte [snk_y + 2], 12
    mov byte [snk_x + 3], 37
    mov byte [snk_y + 3], 12

    ; Draw initial snake
    mov cx, 4
    xor si, si
.draw_init:
    mov dh, [snk_y + si]
    mov dl, [snk_x + si]
    mov al, 'o'
    mov bl, 0x0A
    test si, si
    jnz .not_hd
    mov al, 0x02
    mov bl, 0x0E
.not_hd:
    mov ah, SYS_PUT_CHAR_AT
    int 0x80
    inc si
    loop .draw_init

    call spawn_food
    call draw_hud

.game_loop:
    ; Original comfortable speed: 2 BIOS ticks (~110ms)
    mov ah, SYS_DELAY_TICKS
    mov cx, 2
    int 0x80

    ; Poll input (drain buffer so controls stay responsive)
.poll_in:
    mov ah, SYS_POLL_KEY
    int 0x80
    test ax, ax
    jz .move_snake

    cmp ah, KEY_ESC
    je .exit_app
    cmp ah, KEY_UP
    je .try_up
    cmp al, 'w'
    je .try_up
    cmp al, 'W'
    je .try_up
    cmp ah, KEY_DOWN
    je .try_down
    cmp al, 's'
    je .try_down
    cmp al, 'S'
    je .try_down
    cmp ah, KEY_LEFT
    je .try_left
    cmp al, 'a'
    je .try_left
    cmp al, 'A'
    je .try_left
    cmp ah, KEY_RIGHT
    je .try_right
    cmp al, 'd'
    je .try_right
    cmp al, 'D'
    je .try_right
    jmp .poll_in

.try_up:
    cmp byte [dir_y], 1
    je .move_snake
    mov byte [dir_x], 0
    mov byte [dir_y], -1
    jmp .move_snake
.try_down:
    cmp byte [dir_y], -1
    je .move_snake
    mov byte [dir_x], 0
    mov byte [dir_y], 1
    jmp .move_snake
.try_left:
    cmp byte [dir_x], 1
    je .move_snake
    mov byte [dir_x], -1
    mov byte [dir_y], 0
    jmp .move_snake
.try_right:
    cmp byte [dir_x], -1
    je .move_snake
    mov byte [dir_x], 1
    mov byte [dir_y], 0

.move_snake:
    ; Compute new head (nx, ny)
    mov al, [snk_x]
    add al, [dir_x]
    mov [nx], al
    mov al, [snk_y]
    add al, [dir_y]
    mov [ny], al

    ; Wall collision (interior: col 3..76, row 3..22)
    cmp byte [nx], 3
    jb .game_over
    cmp byte [nx], 76
    ja .game_over
    cmp byte [ny], 3
    jb .game_over
    cmp byte [ny], 22
    ja .game_over

    ; Self collision
    mov cx, [snk_len]
    xor si, si
.chk_self:
    mov al, [snk_x + si]
    cmp al, [nx]
    jne .next_self
    mov al, [snk_y + si]
    cmp al, [ny]
    je .game_over
.next_self:
    inc si
    loop .chk_self

    ; Check if eating food
    mov al, [nx]
    cmp al, [food_x]
    jne .no_eat
    mov al, [ny]
    cmp al, [food_y]
    jne .no_eat

    ; Ate food! Queue +2 segments of visible growth (up to MAX_LEN)
    add word [score], 10
    mov ax, [score]
    cmp ax, [best_score]
    jbe .no_new_best
    mov [best_score], ax
.no_new_best:
    add byte [grow_pending], 2
    ; Quick eat chirp
    mov ah, SYS_PLAY_TONE
    mov bx, 880
    int 0x80
    mov ah, SYS_DELAY_TICKS
    mov cx, 1
    int 0x80
    mov ah, SYS_STOP_TONE
    int 0x80
    mov byte [ate_flag], 1
    jmp .check_grow

.no_eat:
    mov byte [ate_flag], 0

.check_grow:
    cmp byte [grow_pending], 0
    je .erase_tail
    cmp word [snk_len], MAX_LEN - 1
    jae .erase_tail
    dec byte [grow_pending]
    inc word [snk_len]
    jmp .shift_body

.erase_tail:
    ; Erase tail on screen
    mov si, [snk_len]
    dec si
    mov dh, [snk_y + si]
    mov dl, [snk_x + si]
    mov al, ' '
    mov bl, 0x07
    mov ah, SYS_PUT_CHAR_AT
    int 0x80

.shift_body:
    ; Change old head visual to body segment
    mov dh, [snk_y]
    mov dl, [snk_x]
    mov al, 'o'
    mov bl, 0x0A
    mov ah, SYS_PUT_CHAR_AT
    int 0x80

    ; Shift body array right by 1
    mov cx, [snk_len]
    dec cx
    mov si, cx
.shift_l:
    mov al, [snk_x + si - 1]
    mov [snk_x + si], al
    mov al, [snk_y + si - 1]
    mov [snk_y + si], al
    dec si
    loop .shift_l

    ; Store & draw new head
    mov al, [nx]
    mov [snk_x], al
    mov al, [ny]
    mov [snk_y], al
    mov dh, [ny]
    mov dl, [nx]
    mov al, 0x02
    mov bl, 0x0E
    mov ah, SYS_PUT_CHAR_AT
    int 0x80

    cmp byte [ate_flag], 1
    jne .upd_hud_only
    call spawn_food
.upd_hud_only:
    call draw_hud
    jmp .game_loop

.game_over:
    ; Descending game-over tone
    mov ah, SYS_PLAY_TONE
    mov bx, 300
    int 0x80
    mov ah, SYS_DELAY_TICKS
    mov cx, 3
    int 0x80
    mov ah, SYS_PLAY_TONE
    mov bx, 180
    int 0x80
    mov ah, SYS_DELAY_TICKS
    mov cx, 4
    int 0x80
    mov ah, SYS_STOP_TONE
    int 0x80

    mov ah, SYS_DRAW_BOX
    mov dh, 9
    mov dl, 22
    mov ch, 7
    mov cl, 36
    mov bl, 0x4F
    int 0x80

    mov ah, SYS_PRINT_STR_AT
    mov si, str_over
    mov dh, 11
    mov dl, 34
    mov bl, 0x4E
    int 0x80

    mov ah, SYS_PRINT_STR_AT
    mov si, str_retry
    mov dh, 13
    mov dl, 26
    mov bl, 0x4F
    int 0x80

.over_wait:
    mov ah, SYS_GET_KEY
    int 0x80
    cmp ah, KEY_ESC
    je .exit_app
    cmp al, 'r'
    je .new_game
    cmp al, 'R'
    je .new_game
    jmp .over_wait

.exit_app:
    mov ah, SYS_STOP_TONE
    int 0x80
    pop es
    pop ds
    retf

; -----------------------------------------------------------------------------
; draw_hud: Display Score, Best Score & Speed Level on row 0
; -----------------------------------------------------------------------------
draw_hud:
    mov ah, SYS_PRINT_DEC_AT
    mov bx, [score]
    mov dh, 0
    mov dl, 23
    mov cl, 0x0A
    int 0x80

    mov ah, SYS_PRINT_DEC_AT
    mov bx, [best_score]
    mov dh, 0
    mov dl, 37
    mov cl, 0x0B
    int 0x80

    mov ah, SYS_PRINT_DEC_AT
    mov bx, [snk_len]
    mov dh, 0
    mov dl, 49
    mov cl, 0x0E
    int 0x80
    ret

; -----------------------------------------------------------------------------
; spawn_food: Pick random (col 3..76, row 3..22) and draw food
; -----------------------------------------------------------------------------
spawn_food:
    mov ah, SYS_RANDOM
    int 0x80
    xor dx, dx
    mov bx, 74
    div bx                          ; DX = 0..73
    add dl, 3
    mov [food_x], dl

    mov ah, SYS_RANDOM
    int 0x80
    xor dx, dx
    mov bx, 20
    div bx                          ; DX = 0..19
    add dl, 3
    mov [food_y], dl

    mov dh, [food_y]
    mov dl, [food_x]
    mov al, 0x03                    ; Heart ♥
    mov bl, 0x0C                    ; Bright Red
    mov ah, SYS_PUT_CHAR_AT
    int 0x80
    ret

; Data
str_hdr:      db 'AsmOS SNAKE | Score:       | Best:       | Len:    | [WASD/Arrows] [ESC]', 0
str_over:     db 'GAME OVER!', 0
str_retry:    db '[R] Play Again   [ESC] Exit', 0

score:        dw 0
best_score:   dw 0
snk_len:      dw 4
grow_pending: db 0
dir_x:      db 1
dir_y:      db 0
nx:         db 0
ny:         db 0
food_x:     db 0
food_y:     db 0
ate_flag:   db 0

snk_x:      times MAX_LEN db 0
snk_y:      times MAX_LEN db 0
