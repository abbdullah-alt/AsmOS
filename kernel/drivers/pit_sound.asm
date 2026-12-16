; =============================================================================
; AsmOS - PIT Timer, PC Speaker Audio, RTC & LFSR PRNG Driver
; =============================================================================

; -----------------------------------------------------------------------------
; snd_play_freq: Play tone at frequency BX (Hz) via PIT Channel 2 (1193180/Hz)
; If BX < 20, stops sound instead.
; -----------------------------------------------------------------------------
snd_play_freq:
    push ax
    push bx
    push dx

    cmp bx, 20
    jb .stop_it

    ; Compute divisor = 1193180 / BX  (0x001234DC / BX)
    mov dx, 0x0012
    mov ax, 0x34DC
    div bx                          ; AX = PIT divisor

    push ax
    mov al, 0xB6                    ; Channel 2, lobyte/hibyte, mode 3 square wave
    out 0x43, al
    pop ax
    out 0x42, al                    ; Low byte
    mov al, ah
    out 0x42, al                    ; High byte

    ; Enable speaker (bits 0 and 1 of port 0x61)
    in al, 0x61
    or al, 0x03
    out 0x61, al
    jmp .done

.stop_it:
    call snd_stop
.done:
    pop dx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; snd_stop: Silence PC speaker
; -----------------------------------------------------------------------------
snd_stop:
    push ax
    in al, 0x61
    and al, 0xFC
    out 0x61, al
    pop ax
    ret

; -----------------------------------------------------------------------------
; snd_beep: Play frequency BX Hz for CX ticks (~55ms each) then stop
; -----------------------------------------------------------------------------
snd_beep:
    call snd_play_freq
    call tmr_delay_ticks
    call snd_stop
    ret

; -----------------------------------------------------------------------------
; tmr_get_ticks: Out AX = low 16 bits of BIOS tick counter (18.2 Hz)
; -----------------------------------------------------------------------------
tmr_get_ticks:
    push cx
    push dx
    xor ah, ah
    int 0x1A
    mov ax, dx
    pop dx
    pop cx
    ret

; -----------------------------------------------------------------------------
; tmr_delay_ticks: Wait CX BIOS ticks (~55ms per tick)
; -----------------------------------------------------------------------------
tmr_delay_ticks:
    push ax
    push bx
    push cx
    test cx, cx
    jz .done
    call tmr_get_ticks
    mov bx, ax
.wait:
    hlt                             ; Save CPU while waiting for timer IRQ
    call tmr_get_ticks
    sub ax, bx
    cmp ax, cx
    jb .wait
.done:
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; rng_init: Seed 16-bit LFSR from BIOS tick counter
; -----------------------------------------------------------------------------
rng_init:
    push ax
    call tmr_get_ticks
    or ax, 0xACE1                   ; Guarantee non-zero seed
    mov [rng_seed], ax
    pop ax
    ret

; -----------------------------------------------------------------------------
; rng_next: 16-bit Galois LFSR PRNG -> Out: AX = pseudo-random uint16
; -----------------------------------------------------------------------------
rng_next:
    mov ax, [rng_seed]
    test ax, ax
    jnz .shift
    mov ax, 0xACE1
.shift:
    shr ax, 1
    jnc .no_xor
    xor ax, 0xB400
.no_xor:
    mov [rng_seed], ax
    ret

rng_seed: dw 0xACE1
