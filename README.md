# G.O.U.L. Ã¢â‚¬â€ GEARS. Operational & Universal Language (`v2.2-beta`)

> **Ecossistema:** GEARS. Corporation | GEARS. A.T.O.M. *(Light Atom OS)* | G. Studio  
> **Autor:** Gabriel Rossi Pereira Ã¢â‚¬â€ Todos os direitos reservados.

## VisÃƒÂ£o Geral
A **G.O.U.L.** ÃƒÂ© uma linguagem de programaÃƒÂ§ÃƒÂ£o compilada (AOT), estaticamente tipada, autossuficiente (*self-hosted*) e livre de Garbage Collector, projetada para gerar executÃƒÂ¡veis nativos minÃƒÂºsculos sem depender de Python, C, GCC, Clang ou MSVC.

## Arquitetura do Compilador (`v2.2-beta`)
- **`stage0/`**: compilador bootstrap inicial em x86-64 puro (`stage0.asm` + `stage0.hex`), chamando diretamente a API nativa `kernel32.dll`.
- **`stage1/stage1.gu`**: compilador completo escrito **100% em G.O.U.L.** (Lexer, Parser, Codegen x86-64 respeitando a Microsoft x64 ABI e Emissor PE64 dinÃƒÂ¢mico).
- **`bin/goul.exe` / `bin/goul.exe`**: binÃƒÂ¡rios oficiais auto-hospedados (53.248 bytes), com compilaÃƒÂ§ÃƒÂ£o determinÃƒÂ­stica verificada por SHA-256 (`stage2 == stage3`).
- **`std/goul_std.gu`**: biblioteca padrÃƒÂ£o (`v2.1`) com Arena allocator, Paths, Strings, RNG e Units.
- **`SPEC_v1.0.md`**: especificaÃƒÂ§ÃƒÂ£o congelada da linguagem (`v1.0`), definindo recursos estÃƒÂ¡veis vs. experimentais.

## Recursos Suportados (`v2.2-beta`)
- **Tipos:** `i64`, `u64`, `u8`, `f64` (SSE2), `bool`, `*u8`, `*i64`, `void`, `struct` e arrays (`arr[i]`).
- **DeclaraÃƒÂ§ÃƒÂµes:** `fn`, `let`, `let mut`, `extern "win64"`.
- **Controle de fluxo:** `if / else`, `while`, `return`, recursÃƒÂ£o e escopo lÃƒÂ©xico.
- **Operadores:** `+`, `-`, `*`, `/`, `%`, `==`, `!=`, `<`, `>`, `<=`, `>=`, `=`.
- **Literais:** inteiros decimais, hexadecimais (`0x...`) e strings (`"..."` em `.rdata`).
- **IntrÃƒÂ­nsecas de memÃƒÂ³ria:** `load_u8`, `store_u8`, `load_i64`, `store_i64`.

## Uso RÃƒÂ¡pido

### Compilar um programa `.gu`
```powershell
.\bin\goul.exe entrada.gu saida.exe
```

### Auto-CompilaÃƒÂ§ÃƒÂ£o (Self-Hosting)
```powershell
.\bin\goul.exe .\stage1\stage1.gu .\bin\goul_next.exe
```

### Executar a SuÃƒÂ­te de Testes
```powershell
powershell -ExecutionPolicy Bypass -File .\tests\run_tests.ps1
```


## Instalação Rápida no Windows (`PATH`)
1. Baixe `GOUL_v1.0.0_win64.zip` na aba **Releases** e extraia para uma pasta fixa (ex.: `C:\GOUL`).
2. Adicione ao `PATH` do usuário no PowerShell:
```powershell
[Environment]::SetEnvironmentVariable("Path", [Environment]::GetEnvironmentVariable("Path", "User") + ";C:\GOUL", "User")
```
3. Reabra o terminal e execute de qualquer pasta:
```powershell
goul.exe meu_programa.gu
goul.exe meu_programa.gu meu_programa.exe
```
