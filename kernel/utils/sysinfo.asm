; =============================================================================
; AsmOS - Built-in Utility: System & Hardware Info (sysinfo)
; =============================================================================

util_sysinfo:
    pusha
    mov bl, 0x1F
    call vtxt_clear

    ; Outer window
    mov dh, 2
    mov dl, 6
    mov ch, 20
    mov cl, 68
    mov bl, 0x1F
    call vtxt_draw_box

    mov si, si_title
    mov dh, 2
    mov dl, 24
    mov bl, 0x1E
    call vtxt_print_at

    ; OS Version
    mov si, si_lbl_os
    mov dh, 5
    mov dl, 10
    mov bl, 0x1B
    call vtxt_print_at
    mov si, si_val_os
    mov dl, 32
    mov bl, 0x1F
    call vtxt_print_at

    ; CPU Vendor via CPUID (eax=0)
    mov si, si_lbl_cpu
    mov dh, 7
    mov dl, 10
    mov bl, 0x1B
    call vtxt_print_at

    ; Check CPUID availability via EFLAGS bit 21
    pushfd
    pop eax
    mov ecx, eax
    xor eax, 0x00200000
    push eax
    popfd
    pushfd
    pop eax
    xor eax, ecx
    jz .no_cpuid

    xor eax, eax
    cpuid
    mov [si_vendor + 0], ebx
    mov [si_vendor + 4], edx
    mov [si_vendor + 8], ecx
    mov byte [si_vendor + 12], 0
    mov si, si_vendor
    jmp .print_cpu
.no_cpuid:
    mov si, si_val_nocpu
.print_cpu:
    mov dh, 7
    mov dl, 32
    mov bl, 0x1F
    call vtxt_print_at

    ; Conventional Memory via BIOS INT 12h (returns KB in AX)
    mov si, si_lbl_ram
    mov dh, 9
    mov dl, 10
    mov bl, 0x1B
    call vtxt_print_at

    int 0x12
    mov bx, ax
    mov dh, 9
    mov dl, 32
    mov cl, 0x1E
    call vtxt_print_dec_at
    mov si, si_kb
    mov dl, 37
    mov bl, 0x1F
    call vtxt_print_at

    ; BIOS Equipment Word via INT 11h
    mov si, si_lbl_eq
    mov dh, 11
    mov dl, 10
    mov bl, 0x1B
    call vtxt_print_at

    int 0x11
    mov bx, ax
    mov si, si_0x
    mov dh, 11
    mov dl, 32
    mov bl, 0x1F
    call vtxt_print_at
    mov dl, 34
    mov cl, 0x1E
    call vtxt_print_hex16_at

    ; Memory Map Summary
    mov si, si_lbl_map
    mov dh, 13
    mov dl, 10
    mov bl, 0x1E
    call vtxt_print_at

    mov si, si_map1
    mov dh, 15
    mov dl, 12
    mov bl, 0x1F
    call vtxt_print_at
    mov si, si_map2
    mov dh, 16
    mov dl, 12
    call vtxt_print_at
    mov si, si_map3
    mov dh, 17
    mov dl, 12
    call vtxt_print_at
    mov si, si_map4
    mov dh, 18
    mov dl, 12
    call vtxt_print_at

    ; Footer
    mov si, si_footer
    mov dh, 20
    mov dl, 24
    mov bl, 0x1A
    call vtxt_print_at

    call kbd_wait_key
    popa
    ret

si_title:     db ' [ AsmOS Hardware & System Info ] ', 0
si_lbl_os:    db 'Operating System :', 0
si_val_os:    db 'AsmOS v1.0 (16-bit Real Mode x86)', 0
si_lbl_cpu:   db 'CPU Vendor ID    :', 0
si_val_nocpu: db '8086/286/386 (No CPUID)', 0
si_vendor:    times 16 db 0
si_lbl_ram:   db 'Base Memory      :', 0
si_kb:        db ' KB Conventional RAM', 0
si_lbl_eq:    db 'BIOS Equip Flags :', 0
si_0x:        db '0x', 0
si_lbl_map:   db 'Memory Segment Layout:', 0
si_map1:      db '0000:0000 - 0000:03FF  Interrupt Vector Table (INT 80h installed)', 0
si_map2:      db '0000:7C00 - 0000:7DFF  Stage 1 Bootloader (512 bytes)', 0
si_map3:      db '1000:0000 - 1000:3FFF  AsmOS Kernel & Drivers (16 KB)', 0
si_map4:      db '2000:0000 - 2000:FFFF  Dynamic App Execution Segment (64 KB)', 0
si_footer:    db 'Press any key to return to AsmOS...', 0
