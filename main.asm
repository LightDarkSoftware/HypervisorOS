org 0x7C00

jmp 0x0000:start

;********** Setup Registers **********
start:
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    mov [boot_drive], dl
    mov di, 5

    mov ah, 0x00
    mov al, 0x03
    int 0x10

read_disk:
    mov ah, 0x02
    mov al, 0x05
    mov ch, 0x00
    mov cl, 0x02
    mov dh, 0x00
    mov dl, [boot_drive]
    mov bx, 0x7E00
    int 0x13
    jnc read_successfully

    mov ax, 0 ;Reset Disk
    int 0x13
    dec di
    jnz read_disk
    jmp disk_error

read_successfully:
    mov ah, 0x0E
    mov al, '?'
    int 0x10
    jmp 0x0000:0x7E00

disk_error:
    mov ah, 0x0E
    mov al, '!'
    mov bh, 0
    int 0x10

    cli
    hlt
    jmp $-2

boot_drive db 0x00

times 510-($-$$) db 0
dw 0xAA55

org 0x7E00

    xor ax, ax
    mov ds, ax
    mov es, ax

    mov ah, 0x00
    mov al, 0x03
    int 0x10

    jmp main

chip8_emulator:

    ; Clear 16^3 (4096) bytes of memory at 0x9000
    mov di, chip8_memory
    mov cx, 4096
    xor ax, ax
    cld
    rep stosb

    ; Move CHIP-8 fontset into memory at offset 0x0050
    mov si, chip8_fontset
    mov di, chip8_memory + 0x0050
    mov cx, 80
    rep movsb

    ; Move CHIP-8 program into memory at offset 0x0200
    mov si, chip8_program
    mov di, chip8_memory + 0x0200
    mov cx, chip8_program.end - chip8_program
    rep movsb

    ; Set program counter to start of program
    mov word [chip8_pc], 0x0200

    ; Set video mode 0x13 to simulate CHIP-8 video
    mov ax, 0x0013
    int 0x10

    ; Reprogram PIT to run at 60hz
    cli
    mov al, 0x36
    out 0x43, al
    mov ax, 19886
    out 0x40, al
    mov al, ah
    out 0x40, al
    sti

.emulation_loop:
.wait_tick:
    mov ax, [0x046C]
    cmp ax, [last_bios_tick]
    je .wait_tick
    mov [last_bios_tick], ax

    cmp byte [chip8_delay_timer], 0
    je .check_sound_timer
    dec byte [chip8_delay_timer]

.check_sound_timer:
    cmp byte [chip8_sound_timer], 0
    je .keyboard_input
    dec byte [chip8_sound_timer]

.keyboard_input:
    ; If no keyboard input, step CPU
    mov ah, 0x01
    int 0x16
    jz .run_cpu

    ; ESC to power off VM
    mov ah, 0x00
    int 0x16
    cmp al, 0x1B
    je .done

.run_cpu:
    mov cx, 10
.cpu_step:
    push cx

    ; Get program counter and opcode (AX). Swap endianness
    mov si, [chip8_pc]
    and si, 0x0FFF
    mov ax, [chip8_memory + si]
    xchg al, ah

    ; Advance 16-bit program counter by a word
    add word [chip8_pc], 2

    ; Move AX (Which holds opcode) into opcode
    mov [opcode], ax
    call process_opcode

    pop cx
    loop .cpu_step
    jmp .emulation_loop

.done:
    ; Reset PIT
    cli
    mov al, 0x36
    out 0x43, al
    xor al, al
    out 0x40, al
    mov al, ah
    out 0x40, al
    sti

    mov ah, 0x00
    mov al, 0x03
    int 0x10

    mov si, chip8_registers
    mov cx, 16

.print_registers:
    lodsb
    call print_hex_byte
    mov ah, 0x0E
    mov al, ' '
    int 0x10
    dec cx
    jnz .print_registers

    mov ax, 0x0E0A
    int 0x10
    mov al, 0x0D
    int 0x10

    jmp main ; Or hlt

; CHIP-8 test program
chip8_program:
    file "pong.ch8"
.end:

; [-] 16 general purpose registers
; [-] 4kb memory
; [-] index register
; [-] program counter
; [-] stack
; [-] stack pointer
; [-] delay timer
; [-] sound timer
; [ ] keypad
; [-] video
; [-] opcode

chip8_keypad db 16 dup(0)

chip8_memory = 0x9000
opcode dw 0x0000
chip8_pc dw 0x0000
chip8_index dw 0x0000
chip8_sp db 0x00
chip8_stack dw 16 dup(0)
chip8_delay_timer db 0x00
chip8_sound_timer db 0x00
chip8_registers db 16 dup(0)
db 0

last_bios_tick dw 0x0000

chip8_fontset:
    db 0xF0, 0x90, 0x90, 0x90, 0xF0 ; 0
    db 0x20, 0x60, 0x20, 0x20, 0x70 ; 1
    db 0xF0, 0x10, 0xF0, 0x80, 0xF0 ; 2
    db 0xF0, 0x10, 0xF0, 0x10, 0xF0 ; 3
    db 0x90, 0x90, 0xF0, 0x10, 0x10 ; 4
    db 0xF0, 0x80, 0xF0, 0x10, 0xF0 ; 5
    db 0xF0, 0x80, 0xF0, 0x90, 0xF0 ; 6
    db 0xF0, 0x10, 0x20, 0x40, 0x40 ; 7
    db 0xF0, 0x90, 0xF0, 0x90, 0xF0 ; 8
    db 0xF0, 0x90, 0xF0, 0x10, 0xF0 ; 9
    db 0xF0, 0x90, 0xF0, 0x90, 0x90 ; A
    db 0xE0, 0x90, 0xE0, 0x90, 0xE0 ; B
    db 0xF0, 0x80, 0x80, 0x80, 0xF0 ; C
    db 0xE0, 0x90, 0x90, 0x90, 0xE0 ; D
    db 0xF0, 0x80, 0xF0, 0x80, 0xF0 ; E
    db 0xF0, 0x80, 0xF0, 0x80, 0x80 ; F

process_opcode:
    pusha
    mov ax, [opcode]

    ; Check for 16-bit opcodes first
    cmp ax, 0x00E0
    je .op_00E0

    cmp ax, 0x00EE
    je .op_00EE

    ; Move 12-bit values into DX
    mov dx, ax
    and dx, 0x0FFF

    ; Separate ah into 4-bit nibbles
    mov bl, ah
    and bl, 0x0F
    xor bh, bh

    shr ah, 4

    cmp ah, 0x01
    je .op_1NNN
    cmp ah, 0x02
    je .op_2NNN
    cmp ah, 0x03
    je .op_3XNN
    cmp ah, 0x04
    je .op_4XNN
    cmp ah, 0x05
    je .op_5XY0
    cmp ah, 0x06
    je .op_6XNN
    cmp ah, 0x07
    je .op_7XNN
    cmp ah, 0x08
    je .op_8XYN
    cmp ah, 0x09
    je .op_9XY0
    cmp ah, 0x0A
    je .op_ANNN
    cmp ah, 0x0B
    je .op_BNNN
    cmp ah, 0x0C
    je .op_CXNN
    cmp ah, 0x0D
    je .op_DXYN
    cmp ah, 0x0F
    je .op_FXXX

    jmp .done

.op_00E0:
    push es
    mov ax, 0xA000
    mov es, ax
    xor di, di
    xor ax, ax
    mov cx, 32000
    rep stosw
    pop es
    jmp .done

.op_00EE:
    dec byte [chip8_sp]
    mov bl, [chip8_sp]
    xor bh, bh
    shl bl, 1
    mov dx, [chip8_stack + bx]
    mov [chip8_pc], dx
    jmp .done

.op_1NNN:
    mov [chip8_pc], dx
    jmp .done

.op_2NNN:
    mov bl, [chip8_sp]
    xor bh, bh
    shl bl, 1
    mov cx, [chip8_pc]
    mov [chip8_stack + bx], cx
    inc byte [chip8_sp]
    mov [chip8_pc], dx
    jmp .done

.op_3XNN:
    mov al, [chip8_registers + bx]
    mov dx, [opcode]
    and dl, 0x00FF

    cmp al, dl
    jne .done
    add word [chip8_pc], 2
    jmp .done

.op_4XNN:
    mov al, [chip8_registers + bx]
    mov dx, [opcode]
    and dl, 0x00FF

    cmp al, dl
    je .done
    add word [chip8_pc], 2
    jmp .done

.op_5XY0:
    mov al, [chip8_registers + bx]
    mov dx, [opcode]
    shr dx, 4
    and dx, 0x000F

    push bx
    mov bx, dx
    mov dl, [chip8_registers + bx]
    pop bx

    cmp al, dl
    jne .done
    add word [chip8_pc], 2
    jmp .done

.op_6XNN:
    mov [chip8_registers + bx], al
    jmp .done

.op_7XNN:
    add [chip8_registers + bx], al
    jmp .done


.op_8XYN:
    mov dl, al
    and dl, 0x0F

    mov cl, al
    shr cl, 4
    xor ch, ch
    mov si, cx

    mov al, [chip8_registers + bx] ; AL = Vx
    mov ah, [chip8_registers + si] ; AH = Vy

    cmp dl, 0x00
    je .op_8XY0
    cmp dl, 0x01
    je .op_8XY1
    cmp dl, 0x02
    je .op_8XY2
    cmp dl, 0x03
    je .op_8XY3
    cmp dl, 0x04
    je .op_8XY4
    cmp dl, 0x05
    je .op_8XY5
    cmp dl, 0x06
    je .op_8XY6
    cmp dl, 0x07
    je .op_8XY7
    cmp dl, 0x0E
    je .op_8XYE

    jmp .done

.op_8XY0:
    mov [chip8_registers + bx], ah
    jmp .done

.op_8XY1:
    or al, ah
    mov [chip8_registers + bx], al
    jmp .done

.op_8XY2:
    and al, ah
    mov [chip8_registers + bx], al
    jmp .done

.op_8XY3:
    xor al, ah
    mov [chip8_registers + bx], al
    jmp .done

.op_8XY4:
    add al, ah
    mov [chip8_registers + bx], al
    mov byte [chip8_registers + 0x0F], 0
    jnc .done
    mov byte [chip8_registers + 0x0F], 1
    jmp .done

.op_8XY5:
    sub al, ah
    mov [chip8_registers + bx], al
    mov byte [chip8_registers + 0x0F], 1
    jnc .done
    mov byte [chip8_registers + 0x0F], 0
    jmp .done

.op_8XY6:
    shr al, 1
    mov [chip8_registers + bx], al
    mov byte [chip8_registers + 0x0F], 0
    jnc .done
    mov byte [chip8_registers + 0x0F], 1
    jmp .done

.op_8XY7:
    sub ah, al
    mov [chip8_registers + bx], ah
    mov byte [chip8_registers + 0x0F], 1
    jnc .done
    mov byte [chip8_registers + 0x0F], 0
    jmp .done

.op_8XYE:
    shl al, 1
    mov [chip8_registers + bx], al
    mov byte [chip8_registers + 0x0F], 0
    jnc .done
    mov byte [chip8_registers + 0x0F], 1
    jmp .done

.op_9XY0:
    mov al, [chip8_registers + bx]
    mov dx, [opcode]
    shr dx, 4
    and dx, 0x000F

    push bx
    mov bx, dx
    mov dl, [chip8_registers + bx]
    pop bx

    cmp al, dl
    je .done
    add word [chip8_pc], 2
    jmp .done

.op_ANNN:
    mov [chip8_index], dx
    jmp .done

.op_BNNN:
    xor bx, bx
    mov bl, [chip8_registers]
    add dx, bx

    mov [chip8_pc], dx
    jmp .done

.random_seed dw 0x0000

.op_CXNN:
    mov ax, [.random_seed]
    mov dx, 25173
    mul dx
    add ax, 13849
    mov [.random_seed], ax

    mov dx, [opcode]
    and ah, dl
    mov [chip8_registers + bx], ah

    jmp .done

VIDEO_WIDTH equ 64
VIDEO_HEIGHT equ 32
;SCREEN_PITCH equ 320
PIXEL_ON equ 0x0F

.op_DXYN:
    pusha
    push es
    mov ax, 0xA000
    mov es, ax

    ; Clear VF Flag (Register 16) and reload opcode into AX
    mov byte [chip8_registers + 0x0F], 0

    ; uint8_t Vx = (opcode & 0x0F00) >> 8;
    ; uint8_t xPos = chip8_registers[Vx] % VIDEO_WIDTH;
    mov ax, [opcode]
    mov bx, ax
    and bx, 0x0F00
    shr bx, 8
    mov al, [chip8_registers + bx]
    xor ah, ah
    mov cl, VIDEO_WIDTH
    div cl
    mov dl, ah ; DL holds xPos

    ; uint8_t Vy = (opcode & 0x00F0) >> 4;
    ; uint8_t yPos = chip8_registers[Vy] % VIDEO_HEIGHT;
    mov ax, [opcode]
    mov bx, ax
    and bx, 0x00F0
    shr bx, 4
    mov al, [chip8_registers + bx]
    xor ah, ah
    mov cl, VIDEO_HEIGHT
    div cl
    mov dh, ah ; DH holds yPos

    ; uint8_t height = opcode & 0x000F
    mov cx, [opcode]
    and cx, 0x000F

    ; Grab sprite from RAM
    mov si, [chip8_index]
    add si, chip8_memory

    test cx, cx
    jz .dxyn_done

.row_loop: ; for (unsigned int row = 0; row < height; ++row)
    cmp dh, VIDEO_HEIGHT
    jae .dxyn_done

    ; Mode 0x13 is 320x200
    ; uint8_t di = (yPos * 320) + xPos; // Calculate row offset for mode 0x13
    xor bh, bh
    mov bl, dh ; BX now holds Y
    mov di, bx ; DI now holds Y
    shl di, 8 ; DI * (2^8)
    shl bx, 6 ; BX * (2^6)
    add di, bx ; DI = (2^8) + (2^6)

    ; Add DL TO DI to get exact (x, y) position
    xor bh, bh
    mov bl, dl
    add di, bx

    ; uint8_t spriteByte = chip8_memory[chip8_index + row];
    ; Earlier I put:
    ; mov si, [chip8_index]
    ; add si, chip8_memory
    ; SI holds the memory adress of chip8_memory[chip8_index], so AL = chip8_memory[chip8_index]
    lodsb
    mov bl, al

    push cx
    mov cx, 8
    mov bh, dl

.col_loop: ; for (unsigned int col = 0; col < 8; ++col)
    cmp bh, VIDEO_WIDTH
    jae .next_row

    shl bl, 1
    jnc .next_pixel

    cmp byte [es:di], PIXEL_ON
    jne .draw_pixel
    mov byte [chip8_registers + 0x0F], 1

.draw_pixel:
    xor byte [es:di], PIXEL_ON

.next_pixel:
    inc di
    inc bh
    loop .col_loop

.next_row:
    pop cx
    inc dh
    loop .row_loop

.dxyn_done:
    pop es
    popa
    jmp .done

.op_FXXX:
    cmp al, 0x07
    je .op_FX07
    cmp al, 0x15
    je .op_FX15
    cmp al, 0x18
    je .op_FX18
    cmp al, 0x1E
    je .op_FX1E
    cmp al, 0x29
    je .op_FX29
    cmp al, 0x33
    je .op_FX33
    cmp al, 0x55
    je .op_FX55
    cmp al, 0x65
    je .op_FX65
    jmp .done

.op_FX07:
    mov al, [chip8_delay_timer]
    mov [chip8_registers + bx], al
    jmp .done

.op_FX15:
    mov al, [chip8_registers + bx]
    mov [chip8_delay_timer], al
    jmp .done

.op_FX18:
    mov al, [chip8_registers + bx]
    mov [chip8_sound_timer], al
    jmp .done

.op_FX1E:
    mov al, [chip8_registers + bx]
    xor ah, ah
    add [chip8_index], ax
    jmp .done

.op_FX29:
    mov al, [chip8_registers + bx]
    and al, 0x0F
    mov ah, 5
    mul ah
    add ax, 0x0050
    mov [chip8_index], ax
    jmp .done

.op_FX33:
    mov di, [chip8_index]
    add di, chip8_memory

    mov al, [chip8_registers + bx]
    xor ah, ah
    mov cl, 100
    div cl
    mov [di], al

    mov al, ah
    xor ah, ah
    mov cl, 10
    div cl
    mov [di + 1], al ; chip8_memory[chip8_index + 1] = al
    mov [di + 2], ah ; chip8_memory[chip8_index + 2] = ah
    jmp .done

.op_FX55:
    mov di, [chip8_index]
    add di, chip8_memory
    xor cx, cx
    mov cl, bl
    inc cx
    mov si, chip8_registers
.fx55_loop:
    lodsb
    stosb
    loop .fx55_loop
    jmp .done

.op_FX65:
    mov si, [chip8_index]
    add si, chip8_memory
    xor cx, cx
    mov cl, bl
    inc cx
    mov di, chip8_registers
.fx65_loop:
    lodsb
    stosb
    loop .fx65_loop
    jmp .done

.done:
    popa
    ret

; Print HEX byte
print_hex_byte:
    pusha
    mov bl, al

    mov al, bl
    shr al, 4
    call print_nibble

    mov al, bl
    and al, 0x0F
    call print_nibble

    popa
    ret

print_nibble:
    cmp al, 9
    jle .digit
    add al, 7
.digit:
    add al, '0'
    mov ah, 0x0E
    push bx
    mov bl, 0x0F
    int 0x10
    pop bx
    ret

;********** Kernel **********
main:
    mov si, string
    call print_string

;********** Shell **********
shell:
    mov si, prompt
    call print_string

    mov di, buffer
    call get_string

    mov si, buffer
    mov di, command_chip8
    call compare_string
    jc chip8_emulator

    mov si, buffer
    mov di, command_clear
    call compare_string
    jc clear_screen

    mov si, buffer
    mov di, command_reboot
    call compare_string
    jc reboot

    mov si, buffer
    mov di, command_sinfo
    call compare_string
    jc get_system_information

    mov si, command_not_found
    call print_string

    jmp shell

;********** Print string **********
print_string:
    lodsb
    cmp al, 0
    je .done
    mov ah, 0x0E
    int 0x10
    jmp print_string

.done:
    ret

return:
    mov ah, 0x0E
    mov al, 0x0D
    int 0x10
    mov al, 0x0A
    int 0x10
    ret

;********** Print decimal value **********
print_decimal_value:
    xor cx, cx
    mov bx, 10
.divide:
    xor dx, dx
    div bx ;Result in AX, remainder in DX
    push dx
    inc cx
    cmp al, 0
    jnz .divide
.output:
    pop dx
    add dl, '0'
    mov ah, 0x0E
    mov al, dl
    int 0x10
    loop .output
    ret

;********** Get string **********
get_string:
    xor cl, cl
.loop:
    mov ah, 0x00
    int 0x16

    cmp al, 0x0D
    je .return

    cmp al, 0x08
    je .backspace

    cmp cl, 0x3F
    je .loop

    mov ah, 0x0E
    int 0x10

    stosb
    inc cl
    jmp .loop

.backspace:
    cmp cl, 0
    je .loop

    dec di
    mov byte [di], 0
    dec cl

    mov ah, 0x0E
    mov al, 0x08
    int 0x10
    mov al, 0x20
    int 0x10
    mov al, 0x08
    int 0x10

    jmp .loop

.return:
    mov al, 0
    stosb
    mov ah, 0x0E
    mov al, 0x0D
    int 0x10
    mov al, 0x0A
    int 0x10
    ret

;********** Functions **********
reboot:
    jmp 0xFFFF:0x0000

clear_screen:
    mov ah, 0x00
    mov al, 0x03
    int 0x10
    jmp shell

get_system_information:
    mov si, vendorid_label
    call print_string
    xor eax, eax
    cpuid
    mov dword [vendor_id+0], ebx
    mov dword [vendor_id+4], edx
    mov dword [vendor_id+8], ecx
    mov si, vendor_id
    call print_string
    call return

    mov si, descriptor_label
    call print_string
    mov eax, 0x80000002
    cpuid
    mov dword [cpu_descriptor+0], eax
    mov dword [cpu_descriptor+4], ebx
    mov dword [cpu_descriptor+8], ecx
    mov dword [cpu_descriptor+12], edx
    mov eax, 0x80000003
    cpuid
    mov dword [cpu_descriptor+16], eax
    mov dword [cpu_descriptor+20], ebx
    mov dword [cpu_descriptor+24], ecx
    mov dword [cpu_descriptor+28], edx
    mov eax, 0x80000004
    cpuid
    mov dword [cpu_descriptor+32], eax
    mov dword [cpu_descriptor+36], ebx
    mov dword [cpu_descriptor+40], ecx
    mov dword [cpu_descriptor+44], edx
    mov si, cpu_descriptor
    call print_string
    call return

    mov si, basemem_label
    call print_string
    int 0x12
    call print_decimal_value
    mov si, kb_suffix
    call print_string

    call return
    jmp shell

;********** String compare **********
compare_string:
.loop:
    mov al, [si]
    mov bl, [di]

    cmp al, bl
    jne .not_equal

    cmp al, 0
    je .done

    inc si
    inc di
    jmp .loop

.not_equal:
    clc
    ret

.done:
    stc
    ret

string db "HypervisorOS I", 0x0D, 0x0A, 0
prompt db "@ ", 0

command_not_found db "Command invalid.", 0x0D, 0x0A, 0
command_chip8 db "chip8", 0
command_clear db "clear", 0
command_reboot db "reboot", 0
command_sinfo db "sinfo", 0

vendorid_label db "CPU Vendor ID: ", 0
descriptor_label db "Processor Name: ", 0
basemem_label db "Total Conventional Memory: ", 0

vendor_id db "            ", 0
cpu_descriptor db "                                                ", 0

kb_suffix db " KB", 0

buffer db 64 dup(0)

times 512 * 5 - ($-$$) db 0
