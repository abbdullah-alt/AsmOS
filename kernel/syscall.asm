; =============================================================================
; AsmOS - INT 80h Syscall Dispatcher
; =============================================================================
; Registers IVT entry 0x80 (0x0000:0x0200) -> 0x1000:syscall_handler
; =============================================================================

syscall_install:
    push ax
    push es
    cli
    xor ax, ax
    mov es, ax
    mov word [es:0x80 * 4], syscall_handler
    mov word [es:0x80 * 4 + 2], 0x1000
    sti
    pop es
    pop ax
    ret

syscall_handler:
    ; Preserve caller DS so we can switch DS=0x1000 for kernel data
    push ds
    push es
    sti

    ; Special case: SYS_PRINT_STR_AT needs caller's DS intact!
    cmp ah, SYS_PRINT_STR_AT
    je .do_print_str_at

    ; Switch DS to kernel segment (0x1000)
    push ax
    mov ax, 0x1000
    mov ds, ax
    pop ax

    cmp ah, SYS_PUT_CHAR_AT
    je .do_put_char_at
    cmp ah, SYS_CLEAR_SCREEN
    je .do_clear
    cmp ah, SYS_GET_KEY
    je .do_get_key
    cmp ah, SYS_POLL_KEY
    je .do_poll_key
    cmp ah, SYS_PLAY_TONE
    je .do_play_tone
    cmp ah, SYS_STOP_TONE
    je .do_stop_tone
    cmp ah, SYS_DELAY_TICKS
    je .do_delay
    cmp ah, SYS_RANDOM
    je .do_random
    cmp ah, SYS_GET_TICKS
    je .do_get_ticks
    cmp ah, SYS_GET_RTC
    je .do_get_rtc
    cmp ah, SYS_PRINT_DEC_AT
    je .do_print_dec
    cmp ah, SYS_PRINT_HEX_AT
    je .do_print_hex
    cmp ah, SYS_DRAW_BOX
    je .do_draw_box
    cmp ah, SYS_SET_VGA13
    je .do_vga13
    cmp ah, SYS_SET_TEXT03
    je .do_text03
    cmp ah, SYS_VSYNC
    je .do_vsync
    jmp .iret_done

.do_print_str_at:
    call vtxt_print_at
    jmp .iret_done

.do_put_char_at:
    call vtxt_putchar_at
    jmp .iret_done

.do_clear:
    call vtxt_clear
    jmp .iret_done

.do_get_key:
    call kbd_wait_key
    jmp .iret_done

.do_poll_key:
    call kbd_poll_key
    jmp .iret_done

.do_play_tone:
    call snd_play_freq
    jmp .iret_done

.do_stop_tone:
    call snd_stop
    jmp .iret_done

.do_delay:
    call tmr_delay_ticks
    jmp .iret_done

.do_random:
    call rng_next
    jmp .iret_done

.do_get_ticks:
    call tmr_get_ticks
    jmp .iret_done

.do_get_rtc:
    mov ah, 0x02
    int 0x1A
    jmp .iret_done

.do_print_dec:
    call vtxt_print_dec_at
    jmp .iret_done

.do_print_hex:
    call vtxt_print_hex16_at
    jmp .iret_done

.do_draw_box:
    call vtxt_draw_box
    jmp .iret_done

.do_vga13:
    call vtxt_set_vga13
    jmp .iret_done

.do_text03:
    call vtxt_set_mode03
    jmp .iret_done

.do_vsync:
    call vtxt_vsync

.iret_done:
    pop es
    pop ds
    iret
