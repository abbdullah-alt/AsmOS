; =============================================================================
; AsmOS - Disk Driver (BIOS INT 13h, 1-sector LBA-to-CHS Floppy Loader)
; =============================================================================

; -----------------------------------------------------------------------------
; disk_load_sectors: Load CX sectors starting at LBA AX into ES:BX
; Returns: CF=0 on success, CF=1 on failure
; -----------------------------------------------------------------------------
disk_load_sectors:
    push ax
    push bx
    push cx
    push dx
    push si
    push es

    mov [disk_cur_lba], ax
.loop:
    push cx
    mov ax, [disk_cur_lba]
    call disk_read_one
    jc .err_pop

    add bx, 512
    jnc .no_wrap
    mov ax, es
    add ax, 0x1000
    mov es, ax
.no_wrap:
    inc word [disk_cur_lba]
    pop cx
    loop .loop

    clc
    jmp .done

.err_pop:
    pop cx
    stc
.done:
    pop es
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; disk_read_one: Read 1 sector at LBA=AX into ES:BX
; -----------------------------------------------------------------------------
disk_read_one:
    push ax
    push bx
    push cx
    push dx
    push si

    mov [disk_tmp_bx], bx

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
    mov dl, [k_boot_drive]
    mov bx, [disk_tmp_bx]

    mov si, 3
.retry:
    mov ax, 0x0201
    int 0x13
    jnc .ok
    xor ax, ax
    int 0x13
    dec si
    jnz .retry
    stc
    jmp .exit
.ok:
    clc
.exit:
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

disk_cur_lba: dw 0
disk_tmp_bx:  dw 0
