# G.O.U.L. — GEARS. Operational & Universal Language (`v2.2-beta`)

> **Ecossistema:** GEARS. Corporation | GEARS. A.T.O.M. *(Light Atom OS)* | G. Studio  
> **Autor:** Gabriel Rossi Pereira — Todos os direitos reservados.

## Visão Geral
A **G.O.U.L.** é uma linguagem de programação compilada (AOT), estaticamente tipada, autossuficiente (*self-hosted*) e livre de Garbage Collector, projetada para gerar executáveis nativos minúsculos sem depender de Python, C, GCC, Clang ou MSVC.

## Arquitetura do Compilador (`v2.2-beta`)
- **`stage0/`**: compilador bootstrap inicial em x86-64 puro (`stage0.asm` + `stage0.hex`), chamando diretamente a API nativa `kernel32.dll`.
- **`stage1/stage1.gl`**: compilador completo escrito **100% em G.O.U.L.** (Lexer, Parser, Codegen x86-64 respeitando a Microsoft x64 ABI e Emissor PE64 dinâmico).
- **`bin/goul.exe` / `bin/goulc.exe`**: binários oficiais auto-hospedados (53.248 bytes), com compilação determinística verificada por SHA-256 (`stage2 == stage3`).
- **`std/goul_std.gl`**: biblioteca padrão (`v2.1`) com Arena allocator, Paths, Strings, RNG e Units.

## Recursos Suportados (`v2.2-beta`)
- **Tipos:** `i64`, `u64`, `u8`, `f64` (SSE2), `bool`, `*u8`, `*i64`, `void`, `struct` e arrays (`arr[i]`).
- **Declarações:** `fn`, `let`, `let mut`, `extern "win64"`.
- **Controle de fluxo:** `if / else`, `while`, `return`, recursão e escopo léxico.
- **Operadores:** `+`, `-`, `*`, `/`, `%`, `==`, `!=`, `<`, `>`, `<=`, `>=`, `=`.
- **Literais:** inteiros decimais, hexadecimais (`0x...`) e strings (`"..."` em `.rdata`).
- **Intrínsecas de memória:** `load_u8`, `store_u8`, `load_i64`, `store_i64`.

## Uso Rápido

### Compilar um programa `.gl`
```powershell
.\bin\goulc.exe entrada.gl saida.exe
```

### Auto-Compilação (Self-Hosting)
```powershell
.\bin\goulc.exe .\stage1\stage1.gl .\bin\goulc_next.exe
```

### Executar a Suíte de Testes
```powershell
powershell -ExecutionPolicy Bypass -File .\tests\run_tests.ps1
```
