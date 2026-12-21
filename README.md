# G.O.U.L. — GEARS. Operational & Universal Language (`v1.2.0`)

> **Ecossistema:** GEARS. Corporation | GEARS. A.T.O.M. *(Light Atom OS)* | G. Studio  
> **Autor:** Gabriel Rossi Pereira — Licença **MIT** ([LICENSE](LICENSE))

## Visão Geral
A **G.O.U.L.** é uma linguagem de programação compilada (AOT), estaticamente tipada, autossuficiente (*self-hosted*) e livre de Garbage Collector, projetada para gerar executáveis nativos minúsculos sem depender de Python, C, GCC, Clang ou MSVC.

## Arquitetura do Compilador (`v1.2.0`)
- **`stage0/`**: cadeia de bootstrap inicial sem C/LLVM/GCC/MSVC:
  - `stage0/assemble_stage0.ps1`: micro-assembler PowerShell que gera o código de máquina x86-64 em `stage0/stage0.hex`.
  - `stage0/build_stage0.ps1`: converte `stage0/stage0.hex` no executável inicial `stage0.exe` (chamando diretamente `kernel32.dll`).
  - `stage0/stage0.asm`: listagem arquitetural comentada de referência do bootstrap.
- **`stage1/stage1.gu`**: compilador completo escrito **100% em G.O.U.L.** (Lexer com rastreamento `arquivo:linha:coluna`, Parser, sistema de `import` com deduplicação, Codegen x86-64 + SSE2 respeitando a Microsoft x64 ABI e Emissor PE64 dinâmico).
- **`bin/goul.exe`**: binário oficial unificado auto-hospedado (runner direto + compilador AOT), com compilação determinística verificada por SHA-256 (`stage2 == stage3`).
- **`std/goul_std.gu`**: biblioteca padrão (`v2.1`) com Arena allocator, Heap, File I/O, `cli_argc`/`cli_argv`, Paths, Strings, RNG e Units.
- **`alib/`**: biblioteca modular nativa de 8 pacotes genéricos (`math`, `str`, `io`, `rand`, `time`, `term`, `log`, `mem`) importados diretamente com `Alib import <pacote>`.
- **`SPEC.md`**: especificação oficial da linguagem (`v1.2.0`), definindo recursos estáveis vs. experimentais.

### Fronteira `std/` vs. `alib/`
- **`std/goul_std.gu` (infraestrutura de sistema):** fornece alocador Arena, heap, CLI (`cli_argc`/`cli_argv`), manipulação de caminhos, arquivos binários e unidades de engenharia.
- **`alib/` (pacotes modulares leves):** 8 módulos independentes (`math`, `str`, `io`, `rand`, `time`, `term`, `log`, `mem`) importados sob demanda com `Alib import <pacote>`, sem colisão de símbolos com `std/goul_std.gu`.

## Biblioteca Modular (`alib/`)
A **Alib** é o repositório nativo de pacotes reutilizáveis do G.O.U.L. (sem gerenciador externo):
- **`math`** — matemática geral e trigonometria em ponto fixo (`math_abs`, `math_min`, `math_max`, `math_clamp`, `math_lerp`, `math_pow`, `math_gcd`, `math_isqrt`, `math_sin_deg`, `math_cos_deg`, `math_atan2_deg`, `math_hash2`)
- **`str`** — utilitários de strings ASCII (`alib_str_len`, `alib_str_eq`, `alib_to_upper`, `alib_to_lower`)
- **`io`** — saída no console e checagem de arquivos (`io_print`, `io_file_exists`)
- **`rand`** — gerador determinístico de números aleatórios (`rand_next`, `rand_range`)
- **`time`** — contador de milissegundos e pausas (`time_tick_ms`, `time_sleep_ms`)
- **`term`** — console VT100 e buffer ANSI zero-alloc 256 cores / RGB (`term_enable_vt100`, `term_buf_fg256`, `term_buf_rgb`, `term_flush`)
- **`log`** — logger nativo em arquivo (`log_open`, `log_write`, `log_writeln`, `log_close`)
- **`mem`** — alocação virtual Win64 e helpers `u32` (`mem_alloc`, `mem_free`, `mem_zero`, `mem_store_u32`, `mem_load_u32`)

## Recursos Suportados (`v1.2.0`)
- **Tipos:** `i64`, `u64`, `u8`, `f64` (SSE2), `bool`, `*u8`, `*i64`, `void`, `struct` (`ptr.campo`) e arrays (`arr[i]`).
- **Declarações:** `fn`, `let`, `let mut`, `struct`, `import`, `extern "win64"`.
- **Controle de fluxo:** `if / else`, `while`, `return`, recursão e escopo léxico por bloco `{ ... }`.
- **Operadores:** `+`, `-`, `*`, `/`, `%`, unários `-x` e `!x`, lógicos `&&` e `||`, comparações `==`, `!=`, `<`, `>`, `<=`, `>=`, atribuição `=`.
- **Literais:** inteiros decimais, hexadecimais (`0x...`), ponto flutuante (`f64`) e strings (`"..."` em `.rdata`).
- **Intrínsecas de memória:** `load_u8`, `store_u8`, `load_i64`, `store_i64`.

## Uso Rápido

### Abrir o Terminal Interativo (REPL — igual ao Python)
```powershell
.\bin\goul.exe
```

### Executar diretamente um arquivo `.gu` (Runner)
```powershell
.\bin\goul.exe entrada.gu
```

### Compilar para executável nativo `.exe` (AOT)
```powershell
.\bin\goul.exe entrada.gu saida.exe
```

### Auto-Compilação (Self-Hosting)
```powershell
.\bin\goul.exe .\stage1\stage1.gu .\bin\goul_next.exe
```

### Executar a Suíte de Testes
```powershell
powershell -ExecutionPolicy Bypass -File .\tests\run_tests.ps1
```

## Instalação Rápida no Windows (1 Clique)
1. Baixe **[goul_install.exe](https://github.com/gearsbr/G.O.U.L/releases/latest/download/goul_install.exe)** na aba **Releases** e execute com duplo clique.
2. O instalador instala automaticamente em `C:\GOUL`, configura o `PATH` do usuário e associa arquivos **`.gu`** no Windows.
3. Reabra o terminal e digite:
```powershell
goul              # abre o terminal interativo (>>>)
goul app.gu       # executa direto
goul app.gu app.exe  # compila para .exe nativo
```
