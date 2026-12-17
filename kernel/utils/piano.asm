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
    cmp al, '2'
    je .play_twinkle
    cmp al, '3'
    je .play_jingle
    cmp al, '4'
    je .play_panther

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
    mov si, pno_demo_song
    jmp .play_song

.play_twinkle:
    mov si, pno_twinkle_song
    jmp .play_song

.play_jingle:
    mov si, pno_jingle_song
    jmp .play_song

.play_panther:
    mov si, pno_panther_song

.play_song:
    mov bx, [si]
    test bx, bx
    jz .loop
    mov cx, [si + 2]
    call snd_beep
    ; Brief 1-tick rest so repeated notes (e.g. C-C, G-G) sound crisp
    mov cx, 1
    call tmr_delay_ticks
    ; Allow ESC to cancel auto-play mid-song
    call kbd_poll_key
    cmp ah, KEY_ESC
    je .loop
    add si, 4
    jmp .play_song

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
pno_ctrl2:    db '[1]Demo [2]Twinkle [3]Jingle [4]Panther [ESC]Exit', 0

pno_keys:     db 'awsedftgyhujk', 0
pno_freqs:    dw 262, 277, 294, 311, 330, 349, 370, 392, 415, 440, 466, 494, 523

pno_demo_song:
    dw 523, 2, 659, 2, 784, 2, 1047, 4
    dw 784, 2, 659, 2, 523, 4
    dw 587, 2, 698, 2, 880, 2, 1175, 4
    dw 1047, 6, 0, 0

; Twinkle Twinkle Little Star (C4=262, D4=294, E4=330, F4=349, G4=392, A4=440)
pno_twinkle_song:
    ; Twinkle, twinkle, little star
    dw 262, 4, 262, 4, 392, 4, 392, 4, 440, 4, 440, 4, 392, 8
    ; How I wonder what you are
    dw 349, 4, 349, 4, 330, 4, 330, 4, 294, 4, 294, 4, 262, 8
    ; Up above the world so high
    dw 392, 4, 392, 4, 349, 4, 349, 4, 330, 4, 330, 4, 294, 8
    ; Like a diamond in the sky
    dw 392, 4, 392, 4, 349, 4, 349, 4, 330, 4, 330, 4, 294, 8
    ; Twinkle, twinkle, little star
    dw 262, 4, 262, 4, 392, 4, 392, 4, 440, 4, 440, 4, 392, 8
    ; How I wonder what you are
    dw 349, 4, 349, 4, 330, 4, 330, 4, 294, 4, 294, 4, 262, 8
    dw 0, 0

; Jingle Bells (C4=262, D4=294, E4=330, F4=349, G4=392)
pno_jingle_song:
    ; Jingle bells, jingle bells
    dw 330, 3, 330, 3, 330, 6
    dw 330, 3, 330, 3, 330, 6
    ; Jingle all the way
    dw 330, 3, 392, 3, 262, 4, 294, 2, 330, 8
    ; Oh what fun it is to ride
    dw 349, 3, 349, 3, 349, 4, 349, 2
    dw 349, 3, 330, 3, 330, 3, 330, 2, 330, 2
    ; In a one-horse open sleigh
    dw 330, 3, 294, 3, 294, 3, 330, 3, 294, 6, 392, 6
    ; Jingle bells, jingle bells
    dw 330, 3, 330, 3, 330, 6
    dw 330, 3, 330, 3, 330, 6
    ; Jingle all the way
    dw 330, 3, 392, 3, 262, 4, 294, 2, 330, 8
    ; Oh what fun it is to ride
    dw 349, 3, 349, 3, 349, 4, 349, 2
    dw 349, 3, 330, 3, 330, 3, 330, 2, 330, 2
    ; In a one-horse open sleigh!
    dw 392, 3, 392, 3, 349, 3, 294, 3, 262, 8
    dw 0, 0

; The Pink Panther Theme in E minor (1 = silent rest for CX ticks)
; D4=294, D#4=311, E4=330, F#4=370, G4=392, A4=440, Bb4=466, B4=494, C5=523, D5=587, D#5=622, E5=659
pno_panther_song:
    ; "da-DUM" ... "da-DUM" ...
    dw 311, 2, 330, 5, 1, 4
    dw 370, 2, 392, 5, 1, 4
    ; "da-dum, da-dum, da-dum, da-dum, da-DUMMM"
    dw 311, 2, 330, 3, 1, 1
    dw 370, 2, 392, 3, 1, 1
    dw 523, 2, 494, 3, 1, 1
    dw 330, 2, 392, 3, 1, 1
    dw 494, 2, 466, 8, 1, 1
    ; Blues turnaround: A - G - E - D - E
    dw 440, 2, 392, 2, 330, 2, 294, 2, 330, 7, 1, 5
    ; Second pass: "da-DUM" ... "da-DUM" ...
    dw 311, 2, 330, 5, 1, 4
    dw 370, 2, 392, 5, 1, 4
    ; High climb to E5 -> D#5!
    dw 311, 2, 330, 3, 1, 1
    dw 370, 2, 392, 3, 1, 1
    dw 523, 2, 494, 3, 1, 1
    dw 392, 2, 494, 3, 1, 1
    dw 659, 2, 622, 10, 1, 4
    ; Final blues riff: Bb - A - G - E - D - E
    dw 466, 2, 440, 2, 392, 2, 330, 2, 294, 2, 330, 9
    dw 0, 0
