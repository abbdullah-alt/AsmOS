; =============================================================================
; AsmOS - Main 16-bit Real-Mode Kernel (Loaded at 0x1000:0x0000)
; =============================================================================

[BITS 16]
[ORG 0x0000]

%include "include/syscalls.inc"

kernel_entry:
    cli
    mov ax, 0x1000
    mov ds, ax
    mov es, ax
    mov [k_boot_drive], dl
    sti

    ; Initialize hardware & kernel subsystems
    call vtxt_set_mode03
    call rng_init
    call syscall_install

    ; Show brief retro boot splash + chime
    call boot_splash

    ; Enter Hybrid Shell (TUI Launcher <-> CLI Shell)
    jmp shell_main

; -----------------------------------------------------------------------------
; boot_splash: Retro BIOS/OS splash screen with startup chime
; -----------------------------------------------------------------------------
boot_splash:
    mov bl, 0x07
    call vtxt_clear

    mov dh, 5
    mov dl, 14
    mov ch, 13
    mov cl, 52
    mov bl, 0x0B
    call vtxt_draw_box

    mov si, spl_1
    mov dh, 7
    mov dl, 20
    mov bl, 0x0E
    call vtxt_print_at
    mov si, spl_2
    mov dh, 8
    mov dl, 20
    call vtxt_print_at
    mov si, spl_3
    mov dh, 9
    mov dl, 20
    call vtxt_print_at
    mov si, spl_4
    mov dh, 10
    mov dl, 20
    call vtxt_print_at

    mov si, spl_sub
    mov dh, 12
    mov dl, 21
    mov bl, 0x0F
    call vtxt_print_at

    mov si, spl_ok
    mov dh, 14
    mov dl, 21
    mov bl, 0x0A
    call vtxt_print_at

    ; Startup 3-note chime
    mov bx, 523
    mov cx, 2
    call snd_beep
    mov bx, 659
    mov cx, 2
    call snd_beep
    mov bx, 784
    mov cx, 3
    call snd_beep

    mov cx, 8                       ; ~0.45s pause
    call tmr_delay_ticks
    ret

k_boot_drive: db 0

spl_1:   db '   _                  ___  ___ ', 0
spl_2:   db '  /_\  ___ _ __ ___  / _ \/ __|', 0
spl_3:   db ' //_\\/ __| `_ ` _ \| | | \__ \', 0
spl_4:   db '/  _  \__ \ | | | | | |_| |___/', 0
spl_sub: db '16-Bit Bare-Metal x86 Micro-OS v1.0', 0
spl_ok:  db '[OK] INT 80h | PIT | VGA | Disk Ready', 0

; Include kernel subsystems
%include "kernel/drivers/video_text.asm"
%include "kernel/drivers/video_gfx.asm"
%include "kernel/drivers/keyboard.asm"
%include "kernel/drivers/pit_sound.asm"
%include "kernel/drivers/disk.asm"
%include "kernel/syscall.asm"
%include "kernel/utils/sysinfo.asm"
%include "kernel/utils/hexdump.asm"
%include "kernel/utils/clock.asm"
%include "kernel/utils/piano.asm"
%include "kernel/shell/shell.asm"
