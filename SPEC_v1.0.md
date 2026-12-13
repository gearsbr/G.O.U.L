# G.O.U.L. Ã¢â‚¬â€ GEARS. Operational & Universal Language (EspecificaÃƒÂ§ÃƒÂ£o Congelada `v1.0`)

> **Status:** EspecificaÃƒÂ§ÃƒÂ£o Congelada `v1.0` (substitui [SPEC_v0.1.md](SPEC_v0.1.md))  
> **Compilador de ReferÃƒÂªncia:** `goulc` / `goul` (`stage1/stage1.gu`, self-hosted)  
> **Autor:** Gabriel Rossi Pereira Ã¢â‚¬â€ **GEARS.** *(Global Engineering & Advanced Robotic Systems)*  
> **Ecossistema:** GEARS. Corporation | GEARS. A.T.O.M. *(Light Atom OS)* | G. Studio  

---

## 1. Filosofia e Garantias da Linguagem
- **LevÃƒÂ­ssima:** gera executÃƒÂ¡veis nativos minÃƒÂºsculos sem depender de C, GCC, Clang, MSVC ou runtime externo.
- **Autossuficiente (*Self-Hosted*):** o compilador `stage1/stage1.gu` ÃƒÂ© escrito 100% em G.O.U.L. e compila a si mesmo com determinismo bit-a-bit validado por SHA-256 (`stage2 == stage3`).
- **MemÃƒÂ³ria DeterminÃƒÂ­stica:** zero Garbage Collector; controle explÃƒÂ­cito via stack frame dinÃƒÂ¢mico, `VirtualAlloc` e alocador de Arena (`std/goul_std.gu`).

---

## 2. Estrutura LÃƒÂ©xica
- **ExtensÃƒÂ£o oficial:** `.gu` (e pacotes de aplicaÃƒÂ§ÃƒÂ£o `.gap` contendo `main.gu`).
- **ComentÃƒÂ¡rios:** linha ÃƒÂºnica com `// ...` atÃƒÂ© `\n`.
- **Identificadores:** iniciam com letra (`a-z`, `A-Z`) ou `_`, seguidos por letras, dÃƒÂ­gitos ou `_`.
- **Literais:**
  - **Inteiros decimais:** `0`, `42`, `1024` (64 bits com sinal).
  - **Inteiros hexadecimais:** `0x...` (ex.: `0x3000`, `0x80000000`).
  - **Ponto flutuante (`f64`):** literais decimais com ponto (ex.: `3.14`), processados em IEEE-754 via instruÃƒÂ§ÃƒÂµes SSE2.
  - **Strings:** `"..."` alocadas na seÃƒÂ§ÃƒÂ£o `.rdata` terminadas em `0x00` (`*u8`). Strings nÃƒÂ£o fechadas antes de `\n` ou EOF geram erro de compilaÃƒÂ§ÃƒÂ£o.
- **Operadores:**
  - AritmÃƒÂ©ticos: `+`, `-`, `*`, `/`, `%`
  - ComparaÃƒÂ§ÃƒÂ£o: `==`, `!=`, `<`, `>`, `<=`, `>=`
  - AtribuiÃƒÂ§ÃƒÂ£o: `=`
  - Retorno de funÃƒÂ§ÃƒÂ£o: `->`

---

## 3. Sistema de Tipos
| Tipo | Largura | DescriÃƒÂ§ÃƒÂ£o |
| :--- | :--- | :--- |
| `i64` | 64 bits | Inteiro com sinal (tipo padrÃƒÂ£o de registrador `RAX`). |
| `u64` | 64 bits | Inteiro sem sinal de 64 bits. |
| `u8` | 8 bits | Byte / caractere ASCII. |
| `f64` | 64 bits | Ponto flutuante IEEE-754 (operaÃƒÂ§ÃƒÂµes via SSE2, trafegado em 64 bits). |
| `bool` | 64 bits | Booleano (`0` = falso, diferente de `0` = verdadeiro). |
| `*u8`, `*i64` | 64 bits | Ponteiros nativos x86-64. |
| `void` | Ã¢â‚¬â€ | AusÃƒÂªncia de valor de retorno. |
| `struct` | `N * 8` B | Registro de campos sequenciais de 8 bytes acessados por `ptr.campo`. |
| Arrays `arr[i]` | `8` B/elem | IndexaÃƒÂ§ÃƒÂ£o direta sobre ponteiro/base (`*(arr + i * 8)`). |

---

## 4. DeclaraÃƒÂ§ÃƒÂµes, Escopo LÃƒÂ©xico e Controle de Fluxo

### 4.1 FunÃƒÂ§ÃƒÂµes (`fn`)
```goul
fn soma(a: i64, b: i64) -> i64 {
    return a + b;
}
```
- Suporta recursÃƒÂ£o direta e mÃƒÂºtua.
- Ponto de entrada obrigatÃƒÂ³rio em executÃƒÂ¡veis: `fn main() -> i64`.

### 4.2 VariÃƒÂ¡veis (`let` / `let mut`) e Escopo LÃƒÂ©xico
```goul
let x: i64 = 10;
let mut acc: i64 = 0;
```
- **Escopo lÃƒÂ©xico por bloco `{ ... }`:** ao entrar em um bloco, o contador de locais (`loc_cnt`) ÃƒÂ© salvo; ao sair do bloco, ÃƒÂ© restaurado, permitindo sombreamento (*shadowing*) e reuso limpo de nomes sem vazar variÃƒÂ¡veis para fora do bloco.
- **Stack Frame DinÃƒÂ¢mico:** o compilador registra o pico de variÃƒÂ¡veis locais (`max_loc_cnt`) por funÃƒÂ§ÃƒÂ£o e calcula o frame alinhado a 16 bytes (`((max_loc * 8 + 128 + 15) / 16) * 16`), sem limite fixo de variÃƒÂ¡veis locais.

### 4.3 Estruturas (`struct`)
```goul
struct Vec3 {
    x: f64,
    y: f64,
    z: f64
}
```
- Cada campo ocupa 8 bytes sequenciais (`offset = idx * 8`).
- Acesso de leitura/escrita via `ptr.campo`.

### 4.4 Controle de Fluxo
- `if <expr> { ... }` e `if <expr> { ... } else { ... }`
- `while <expr> { ... }`
- `return <expr>;` ou `return;`

---

## 5. Sistema de Imports (`Alib import`)
A linguagem suporta importaÃƒÂ§ÃƒÂ£o textual prÃƒÂ©-compilaÃƒÂ§ÃƒÂ£o no inÃƒÂ­cio de linha:
```goul
Alib import <pacote>
// ou
alib import <pacote>
```
- O compilador localiza `<pacote>.gu` ou `<pacote>/mod.gu` nos diretÃƒÂ³rios configurados de biblioteca (`Alib`, `std`) e expande o cÃƒÂ³digo do mÃƒÂ³dulo **atÃƒÂ© antes de `fn main(`** para evitar colisÃƒÂ£o com testes embutidos do pacote.

---

## 6. Interoperabilidade (`extern "win64"` e Win32 DinÃƒÂ¢mico)
```goul
extern "win64" fn VirtualAlloc(addr: i64, size: i64, flType: i64, flProtect: i64) -> *u8;
```
- **IAT Nativa (`kernel32.dll`):** `ExitProcess`, `CreateFileA`, `GetFileSizeEx`, `VirtualAlloc`, `ReadFile`, `WriteFile`, `CloseHandle`, `GetCommandLineA`, `LoadLibraryA`, `GetProcAddress`.
- **Chamadas DinÃƒÂ¢micas (`call_win`):** qualquer funÃƒÂ§ÃƒÂ£o de qualquer DLL (`user32.dll`, `gdi32.dll`, `msvcrt.dll`, etc.) pode ser carregada via `LoadLibraryA` + `GetProcAddress` e invocada respeitando a Microsoft x64 ABI.

---

## 7. ConvenÃƒÂ§ÃƒÂµes de MemÃƒÂ³ria e IntrÃƒÂ­nsecas
- **ABI (Windows x64):**
  - Argumentos 1..4 em `RCX`, `RDX`, `R8`, `R9`; argumentos 5..7 na pilha (`[RSP+0x20..0x30]`).
  - Shadow space de 32 bytes preservado; pilha alinhada a 16 bytes antes de `CALL`.
  - Valor de retorno em `RAX`.
- **IntrÃƒÂ­nsecas de MemÃƒÂ³ria:**
  - `load_u8(addr)` / `store_u8(addr, val)` Ã¢â‚¬â€ leitura/escrita de 1 byte.
  - `load_i64(addr)` / `store_i64(addr, val)` Ã¢â‚¬â€ leitura/escrita de 8 bytes.
- **Biblioteca PadrÃƒÂ£o (`std/goul_std.gu` v2.1):**
  - Fornece alocador **Arena** (`O(1)` reset/free), utilitÃƒÂ¡rios de **Paths**, **Strings**, **RNG** e **Units**.

---

## 8. DiagnÃƒÂ³sticos do Compilador
Erros lÃƒÂ©xicos, sintÃƒÂ¡ticos e de leitura de arquivo sÃƒÂ£o reportados em `stderr` no formato padronizado com cÃƒÂ³digo de saÃƒÂ­da `1`:
```text
[G.O.U.L. ERROR] <arquivo>:<linha>:<coluna>: <motivo>
```
Exemplos:
- `[G.O.U.L. ERROR] app.gu:12:5: Expected ';' after 'let' declaration`
- `[G.O.U.L. ERROR] app.gu:4:18: Unterminated string literal`
- `[G.O.U.L. ERROR] app.gu:1:1: Unexpected top-level token (expected 'fn', 'struct', or 'extern')`

---

## 9. Modos de ExecuÃƒÂ§ÃƒÂ£o e Targets
- **CompilaÃƒÂ§ÃƒÂ£o AOT:** `goul.exe entrada.gu saida.exe`
- **ExecuÃƒÂ§ÃƒÂ£o Direta (Runner):** `goul.exe entrada.gu` (compila em diretÃƒÂ³rio temporÃƒÂ¡rio, executa e limpa o executÃƒÂ¡vel ao sair).
- **Targets suportados pelo emissor:**
  - `--target=win64` (padrÃƒÂ£o): PE32+ x86-64 (`.text` em `RVA 0x1000`, `.rdata` em `RVA 0x20000`).
  - `--target=linux64`: emissor ELF64.
  - `--target=atom-os`: binÃƒÂ¡rio plano *freestanding* para GEARS. A.T.O.M.

---

## 10. Matriz de Estabilidade (`v1.0` EstÃƒÂ¡vel vs. Experimental)

### EstÃƒÂ¡vel (Garantido em `v1.0`)
- Tipos primitivos: `i64`, `u64`, `u8`, `f64` (SSE2), `bool`, `*u8`, `*i64`, `void`.
- `struct`, acesso `ptr.campo` e indexaÃƒÂ§ÃƒÂ£o `arr[i]`.
- `fn`, recursÃƒÂ£o, `let`, `let mut`, `if / else`, `while`, `return`, escopo lÃƒÂ©xico por bloco e stack frame dinÃƒÂ¢mico.
- IntrÃƒÂ­nsecas `load_u8`, `store_u8`, `load_i64`, `store_i64`.
- `extern "win64"` + `LoadLibraryA` / `GetProcAddress` / `call_win`.
- Target `win64` (PE64) e execuÃƒÂ§ÃƒÂ£o direta `.gu` / `.gap`.
- CompilaÃƒÂ§ÃƒÂ£o determinÃƒÂ­stica self-hosted (`stage2 == stage3`) e diagnÃƒÂ³sticos `arquivo:linha:coluna`.
- Biblioteca padrÃƒÂ£o `std/goul_std.gu` (Arena, Paths, Strings, RNG, Units).

### Experimental / Planejado (Sujeito a mudanÃƒÂ§as)
- Targets `--target=linux64` (ELF64) e `--target=atom-os` (Flat Binary).
- Sistema de mÃƒÂ³dulos `Alib import` (resoluÃƒÂ§ÃƒÂ£o avanÃƒÂ§ada de dependÃƒÂªncias e namespaces).
- VerificaÃƒÂ§ÃƒÂ£o estÃƒÂ¡tica de unidades fÃƒÂ­sicas em tempo de compilaÃƒÂ§ÃƒÂ£o (`mm`, `sec`, `mm_s`, `deg_c`, `vec3<T>`) e ownership linear (`own` / `move`) descritos originalmente na visÃƒÂ£o da `SPEC_v0.1.md`.
- VerificaÃƒÂ§ÃƒÂ£o estrita de tipos em expressÃƒÂµes mistas e sÃƒÂ­mbolos nÃƒÂ£o resolvidos em `resolve_fixups`.
