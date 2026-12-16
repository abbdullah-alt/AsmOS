; =============================================================================
; AsmOS - Stage 1 Bootloader (512-byte Floppy Boot Sector)
; =============================================================================
; Loaded by BIOS at 0x0000:0x7C00.
; Loads the 16 KB Kernel from LBA sectors 1..32 into 0x1000:0x0000
; using 1-sector-at-a-time LBA-to-CHS BIOS INT 13h reads, then jumps to kernel.
; =============================================================================

[BITS 16]
[ORG 0x7C00]

KERNEL_SEG      equ 0x1000
KERNEL_LBA      equ 1
KERNEL_SECTORS  equ 32              ; 32 * 512 = 16 KB kernel budget

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti

    mov [boot_drive], dl            ; Preserve BIOS boot drive number

    ; Set standard 80x25 color text mode
    mov ax, 0x0003
    int 0x10

    mov si, msg_boot
    call print_bios

    ; Load KERNEL_SECTORS sectors starting at LBA 1 into 0x1000:0x0000
    mov ax, KERNEL_SEG
    mov es, ax
    xor bx, bx                      ; ES:BX = 0x1000:0x0000

    mov word [cur_lba], KERNEL_LBA
    mov cx, KERNEL_SECTORS

.load_loop:
    push cx
    mov ax, [cur_lba]
    call read_sector_lba
    jc disk_error

    ; Advance buffer by 512 bytes
    add bx, 512
    jnc .no_seg_wrap
    mov ax, es
    add ax, 0x1000
    mov es, ax
.no_seg_wrap:
    inc word [cur_lba]

    ; Print progress dot
    mov ah, 0x0E
    mov al, '.'
    int 0x10

    pop cx
    loop .load_loop

    mov si, msg_ok
    call print_bios

    ; Jump to Kernel at 0x1000:0x0000 with DL = boot_drive
    mov dl, [boot_drive]
    jmp KERNEL_SEG:0x0000

; -----------------------------------------------------------------------------
; read_sector_lba: Read 1 sector at LBA=AX into ES:BX (1.44MB floppy: SPT=18, H=2)
; Returns CF=0 on success, CF=1 on failure after 3 retries
; -----------------------------------------------------------------------------
read_sector_lba:
    push ax
    push bx
    push cx
    push dx
    push si

    mov [tmp_bx], bx
    xor dx, dx
    mov bx, 18
    div bx                          ; AX = LBA/18, DX = LBA%18
    inc dl
    mov cl, dl                      ; CL = sector (1..18)

    xor dx, dx
    mov bx, 2
    div bx                          ; AX = cylinder, DX = head
    mov ch, al                      ; CH = cylinder
    mov dh, dl                      ; DH = head
    mov dl, [boot_drive]
    mov bx, [tmp_bx]

    mov si, 3                       ; 3 retry attempts
.retry:
    mov ax, 0x0201                  ; AH=02h (read), AL=1 sector
    int 0x13
    jnc .done
    ; Reset disk system and retry
    xor ax, ax
    int 0x13
    dec si
    jnz .retry
    stc
.done:
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

disk_error:
    mov si, msg_err
    call print_bios
    cli
    hlt
    jmp $

print_bios:
    push ax
    push si
.loop:
    lodsb
    test al, al
    jz .done
    mov ah, 0x0E
    int 0x10
    jmp .loop
.done:
    pop si
    pop ax
    ret

; Data
boot_drive: db 0
cur_lba:    dw 0
tmp_bx:     dw 0
msg_boot:   db 'AsmOS Bootloader v1.0 - Loading Kernel', 0
msg_ok:     db ' OK!', 13, 10, 0
msg_err:    db 13, 10, 'DISK READ ERROR! Halting.', 0

; Pad to 510 bytes and add BIOS boot signature
times 510 - ($ - $$) db 0
dw 0xAA55
