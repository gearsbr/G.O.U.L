# G.O.U.L. — Arquitetura Técnica do Compilador (`v1.3`)

> **Autor:** Gabriel Rossi Pereira — **GEARS.** *(Global Engineering & Advanced Robotic Systems)*  
> **Ecossistema:** GEARS. Corporation | GEARS. A.T.O.M. *(Light Atom OS)* | G. Studio

---

## 1. Visão Modular (Separação Front-End / Core / Multi-Target)
O compilador `goulc` (`goul/stage1/stage1.goul`) é 100% auto-hospedado (*self-hosted*), determinístico e reprodutível bit-a-bit (validado por SHA-256 em `stage2 == stage3`).

```text
Front-End & Core (Independente de SO)
├── Lexer (espaços, //, decimais, hex 0x..., f64, strings "...", operadores)
├── Tabela de Símbolos com Escopo Léxico por Bloco { ... } (busca reversa)
├── Parser Recursivo Descendente (struct, fn, let/mut, if/else, while, return, arr[i], ptr.campo)
└── Gerador de Código x86-64 + SSE2 (Stack Frame Dinâmico alinhado a 16B)

Camada de Target (Isolada)
├── --target=win64 (Atual): Emissor PE32+ (.text + .rdata + IAT kernel32/user32/gdi32)
├── --target=linux64 (Planejado): Emissor ELF64 + syscalls POSIX
└── --target=atom-os (Planejado): Freestanding bare-metal para Light Atom OS
```

## 2. Regras de ABI & Memória Determinística
- **Zero Garbage Collector:** Alocação por arenas/regiões (`VirtualAlloc` no `win64`).
- **Microsoft x64 ABI:**
  - Argumentos 1..4 em `RCX, RDX, R8, R9`; argumentos 5..7 em `[RSP+0x20..0x30]`.
  - Stack Frame dinâmico calculado ao final de cada função: `frame = ((max_locals * 8 + 96 + 15) / 16) * 16`, garantindo alinhamento estrito de 16 bytes e **sem limite de 26 variáveis locais**.
  - Retorno em `RAX` (inteiros, ponteiros e `f64` IEEE-754 de 64 bits trafegados via `movq`).
- **Escopo Léxico por Bloco (`{ ... }`):** `parse_block` salva e restaura `loc_cnt`, enquanto `max_loc_cnt` preserva o pico para o cálculo do stack frame.

## 3. Emissor PE64 (`--target=win64`)
- **`.text`** (`RVA 0x1000`, janela virtual `0x1F000` = 124 KB contíguos).
- **`.rdata`** (`RVA 0x20000`, Import Directory Table + ILT + IAT + pool de strings literais).
- Tamanho típico do executável compilado: **2.5 KB** (programas simples) a **39 KB** (o próprio compilador `goulc.exe`).
