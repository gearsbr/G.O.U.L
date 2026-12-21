# G.O.U.L. — Arquitetura Técnica do Compilador (`v1.2.0`)

> **Autor:** Gabriel Rossi Pereira — **GEARS.** *(Global Engineering & Advanced Robotic Systems)*  
> **Ecossistema:** GEARS. Corporation | GEARS. A.T.O.M. *(Light Atom OS)* | G. Studio

---

## 1. Visão Modular (Front-End / Core / Multi-Target)
O compilador oficial **`bin/goul.exe`** (`stage1/stage1.gu`) é 100% auto-hospedado (*self-hosted*), determinístico e reprodutível bit-a-bit (validado por SHA-256 em `stage2 == stage3`).

```text
Bootstrap Independente (stage0/)
├── assemble_stage0.ps1  (micro-assembler PowerShell -> gera stage0.hex / stage0.exe)
├── build_stage0.ps1     (reconstrói stage0.exe a partir de stage0.hex)
└── stage0.asm           (listagem arquitetural resumida de referência)

Front-End & Core (stage1/stage1.gu)
├── Pré-processador de imports (import / Alib import com deduplicação e fallback C:\GOUL\)
├── Lexer (//, decimais, hex 0x..., f64, strings com escapes \n \r \t \0, operadores - ! && ||)
├── Tabela de Símbolos com Escopo Léxico por Bloco { ... } (erro explícito em variável não declarada)
├── Parser Recursivo Descendente (struct, fn, let/mut, if/else, while, return, arr[i], ptr.campo)
└── Gerador de Código x86-64 + SSE2 (short-circuit &&/||, Stack Frame Dinâmico alinhado a 16B)

Camada de Target
├── --target=win64   (Estável, padrão): Emissor PE32+ (.text + .rdata + IAT kernel32.dll)
├── --target=linux64 (Experimental, emissor implementado): Emissor ELF64
└── --target=atom-os (Experimental, emissor implementado): Binário plano freestanding
```

## 2. Regras de ABI & Memória Determinística
- **Zero Garbage Collector:** Alocação explícita via `VirtualAlloc` / `VirtualFree` (via `GetProcAddress` em `std/` e `alib/mem`).
- **Microsoft x64 ABI:**
  - Argumentos 1..4 em `RCX, RDX, R8, R9`; argumentos 5..10 na pilha (`[RSP+0x20..0x48]`, lidos em `[RBP+0x30..0x58]`).
  - Stack Frame dinâmico alinhado a 16 bytes: `frame = ((max_locals * 8 + 128 + 15) / 16) * 16`.
  - Retorno em `RAX` (inteiros, ponteiros e `f64` IEEE-754 de 64 bits trafegados via `movq`).
- **Escopo Léxico por Bloco (`{ ... }`):** `parse_block` salva e restaura `loc_cnt`, enquanto `max_loc_cnt` preserva o pico para o cálculo do stack frame.

## 3. Emissor PE64 (`--target=win64`)
- **`.text`** (`RVA 0x1000`): código de máquina x86-64 nativo.
- **`.rdata`** (`RVA 0x80000`): Import Directory Table + ILT + IAT (`kernel32.dll`: 10 funções nativas; demais DLLs carregadas dinamicamente via `LoadLibraryA` + `GetProcAddress` + `call_win`) + pool de strings literais.
- Tamanho típico do executável compilado: **2.5 KB** (programas simples) a **~81 KB** (o próprio compilador `bin/goul.exe`, com REPL, runner, AOT e ícone embutido).
