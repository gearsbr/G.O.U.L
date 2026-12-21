; G.O.U.L. (GEARS. Operational & Universal Language)
; Ecossistema: GEARS. Corporation | GEARS. Atom (Light Atom OS) | G. Studio
; Copyright (c) 2026 Gabriel Rossi Pereira / GEARS. Corporation. Todos os direitos reservados.

; =============================================================================
; Listagem arquitetural resumida (implementação completa em assemble_stage0.ps1)
; G.O.U.L. Stage 0 Bootstrap Compiler — Fase 1A (x86-64 Puro, Windows PE64)
; Sem Python, sem C, sem CRT — chama diretamente kernel32.dll
;
; Evoluções da Fase 1A:
;   1. IAT expandida: CreateFileA, GetFileSizeEx, VirtualAlloc, ReadFile,
;      WriteFile, CloseHandle, ExitProcess.
;   2. Leitura de arquivos .gu de qualquer tamanho (sem limite de 495B).
;   3. Alocação dinâmica via VirtualAlloc:
;        - R12 = src_buf  (file_size + 1 bytes)
;        - R13 = out_buf  (256 KB para montagem dinâmica do PE64)
;        - R15 = sym_buf  (64 KB reservado para símbolos/labels da Fase 1B)
;   4. Cálculo dinâmico de SizeOfCode, VirtualSize, SizeOfRawData e SizeOfImage.
; =============================================================================

_start:                                 ; RVA 0x1000
    sub rsp, 0x48                       ; Alinha RSP a 16 + shadow space + stack args

    ; 1. hIn = CreateFileA("input.gu", GENERIC_READ, 1, 0, OPEN_EXISTING, 0x80, 0)
    lea rcx, [rip + str_input]          ; RVA 0x2140
    mov edx, 0x80000000
    mov r8d, 1
    xor r9d, r9d
    mov qword ptr [rsp + 0x20], 3
    mov qword ptr [rsp + 0x28], 0x80
    mov qword ptr [rsp + 0x30], 0
    call qword ptr [rip + iat_CreateFileA]
    mov rbx, rax                        ; rbx = hIn

    ; 2. GetFileSizeEx(hIn, &file_size)
    mov rcx, rbx
    lea rdx, [rip + file_size]          ; RVA 0x37E0
    call qword ptr [rip + iat_GetFileSizeEx]

    ; 3. R12 = VirtualAlloc(0, file_size + 1, MEM_COMMIT|MEM_RESERVE=0x3000, PAGE_READWRITE=4)
    xor ecx, ecx
    mov rdx, qword ptr [rip + file_size]
    inc rdx
    mov r8d, 0x3000
    mov r9d, 4
    call qword ptr [rip + iat_VirtualAlloc]
    mov r12, rax                        ; r12 = src_buf dinâmico

    ; 4. ReadFile(hIn, R12, file_size, &io_count, 0) + CloseHandle(hIn)
    mov rcx, rbx
    mov rdx, r12
    mov r8, qword ptr [rip + file_size]
    lea r9, [rip + io_count]            ; RVA 0x37F0
    mov qword ptr [rsp + 0x20], 0
    call qword ptr [rip + iat_ReadFile]
    mov rcx, rbx
    call qword ptr [rip + iat_CloseHandle]

    ; 5. R13 = VirtualAlloc(0, 262144, 0x3000, 4) -> out_buf (256 KB)
    xor ecx, ecx
    mov edx, 262144
    mov r8d, 0x3000
    mov r9d, 4
    call qword ptr [rip + iat_VirtualAlloc]
    mov r13, rax

    ; 6. R15 = VirtualAlloc(0, 65536, 0x3000, 4) -> sym_buf (64 KB para Fase 1B)
    xor ecx, ecx
    mov edx, 65536
    mov r8d, 0x3000
    mov r9d, 4
    call qword ptr [rip + iat_VirtualAlloc]
    mov r15, rax

    ; 7. Parser inicial sobre R12 (ignora comentários '//' e lê inteiro após 'return')
    ;    ... resultado inteiro em EAX ...

    ; 8. Emissor PE64 Dinâmico em R13:
    ;    - Copia cabeçalho base (512B) para R13 + 0x000
    ;    - Emite código x86-64 em R13 + 0x200 e mede R14 = text_len
    ;    - Calcula text_raw = (R14 + 0x1FF) & ~0x1FF
    ;    - Atualiza SizeOfCode, VirtualSize, SizeOfRawData e SizeOfImage no header PE
    ;    - Copia .rdata (512B) para R13 + 0x200 + text_raw
    ;    - Grava output.exe com tamanho total = 0x200 + text_raw + 0x200 bytes
