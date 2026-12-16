; =============================================================================
; AsmOS - Built-in Utility: PC Speaker Piano & Chiptune Synth (PIT Channel 2)
; =============================================================================

util_piano:
    pusha
    mov byte [pno_oct], 1           ; 0=low, 1=mid (C4), 2=high (C5)

.draw_ui:
    mov bl, 0x07
    call vtxt_clear

    mov dh, 2
    mov dl, 8
    mov ch, 19
    mov cl, 64
    mov bl, 0x0D
    call vtxt_draw_box

    mov si, pno_title
    mov dh, 2
    mov dl, 23
    mov bl, 0x0E
    call vtxt_print_at

    ; Draw visual ASCII piano keys
    mov si, pno_art1
    mov dh, 6
    mov dl, 16
    mov bl, 0x0F
    call vtxt_print_at
    mov si, pno_art2
    mov dh, 7
    call vtxt_print_at
    mov si, pno_art3
    mov dh, 8
    call vtxt_print_at
    mov si, pno_art4
    mov dh, 9
    call vtxt_print_at
    mov si, pno_art5
    mov dh, 10
    call vtxt_print_at
    mov si, pno_art6
    mov dh, 11
    call vtxt_print_at
    mov si, pno_art7
    mov dh, 12
    call vtxt_print_at

    ; Show octave & controls
    mov si, pno_oct_lbl
    mov dh, 15
    mov dl, 16
    mov bl, 0x0B
    call vtxt_print_at
    mov al, [pno_oct]
    add al, '3'
    mov dl, 34
    mov bl, 0x0E
    call vtxt_putchar_at

    mov si, pno_ctrl1
    mov dh, 17
    mov dl, 16
    mov bl, 0x07
    call vtxt_print_at
    mov si, pno_ctrl2
    mov dh, 18
    mov dl, 16
    call vtxt_print_at

.loop:
    call kbd_wait_key
    cmp ah, KEY_ESC
    je .exit

    ; Convert uppercase to lowercase
    cmp al, 'A'
    jb .check_special
    cmp al, 'Z'
    ja .check_special
    add al, 32

.check_special:
    cmp al, 'z'
    je .oct_down
    cmp al, 'x'
    je .oct_up
    cmp al, '1'
    je .play_demo

    ; Look up key in pno_keys table (13 notes C..C+1)
    mov si, pno_keys
    xor bx, bx
.find:
    cmp byte [si + bx], 0
    je .loop
    cmp [si + bx], al
    je .found
    inc bx
    jmp .find

.found:
    shl bx, 1
    mov bx, [pno_freqs + bx]        ; Base C4..C5 frequency
    cmp byte [pno_oct], 0
    jne .not_low
    shr bx, 1
    jmp .do_play
.not_low:
    cmp byte [pno_oct], 2
    jne .do_play
    shl bx, 1
.do_play:
    ; Display current frequency
    push bx
    mov si, pno_freq_lbl
    mov dh, 15
    mov dl, 44
    mov bl, 0x0A
    call vtxt_print_at
    pop bx
    push bx
    mov dh, 15
    mov dl, 51
    mov cl, 0x0E
    call vtxt_print_dec_at
    mov si, pno_hz
    mov dl, 56
    mov bl, 0x0A
    call vtxt_print_at
    pop bx

    mov cx, 3                       ; ~165ms tone
    call snd_beep
    jmp .loop

.oct_down:
    cmp byte [pno_oct], 0
    je .loop
    dec byte [pno_oct]
    jmp .draw_ui

.oct_up:
    cmp byte [pno_oct], 2
    je .loop
    inc byte [pno_oct]
    jmp .draw_ui

.play_demo:
    ; Short classic 8-bit arpeggio melody
    mov si, pno_demo_song
.demo_l:
    mov bx, [si]
    test bx, bx
    jz .loop
    mov cx, [si + 2]
    call snd_beep
    add si, 4
    jmp .demo_l

.exit:
    call snd_stop
    popa
    ret

pno_oct:      db 1
pno_title:    db ' [ AsmOS PC Speaker Piano & Synth ] ', 0
pno_art1:     db '+----+----+----+----+----+----+----+----+', 0
pno_art2:     db '|   |W|  |E|   |   |T|  |Y|  |U|   |    |', 0
pno_art3:     db '|   |#|  |#|   |   |#|  |#|  |#|   |    |', 0
pno_art4:     db '|   +-+  +-+   |   +-+  +-+  +-+   |    |', 0
pno_art5:     db '|    |    |    |    |    |    |    |    |', 0
pno_art6:     db '| A  | S  | D  | F  | G  | H  | J  | K  |', 0
pno_art7:     db '+----+----+----+----+----+----+----+----+', 0
pno_oct_lbl:  db 'Current Octave  : ', 0
pno_freq_lbl: db 'Freq: ', 0
pno_hz:       db ' Hz   ', 0
pno_ctrl1:    db '[A-K] White Keys | [W,E,T,Y,U] Sharps | [Z/X] Octave', 0
pno_ctrl2:    db '[1] Play 8-bit Demo Melody            | [ESC] Exit', 0

pno_keys:     db 'awsedftgyhujk', 0
pno_freqs:    dw 262, 277, 294, 311, 330, 349, 370, 392, 415, 440, 466, 494, 523

pno_demo_song:
    dw 523, 2, 659, 2, 784, 2, 1047, 4
    dw 784, 2, 659, 2, 523, 4
    dw 587, 2, 698, 2, 880, 2, 1175, 4
    dw 1047, 6, 0, 0
