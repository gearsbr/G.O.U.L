# G.O.U.L. — GEARS. Operational & Universal Language (Especificação `v1.2.0`)

> **Status:** Especificação Estável (`v1.2.0`)  
> **Compilador de Referência:** `goul.exe` (`stage1/stage1.gu`, self-hosted)  
> **Autor:** Gabriel Rossi Pereira — **GEARS.** *(Global Engineering & Advanced Robotic Systems)*  
> **Ecossistema:** GEARS. Corporation | GEARS. A.T.O.M. *(Light Atom OS)* | G. Studio  

---

## 1. Filosofia e Garantias da Linguagem
- **Levíssima:** gera executáveis nativos minúsculos sem depender de C, GCC, Clang, MSVC ou runtime externo.
- **Autossuficiente (*Self-Hosted*):** o compilador `stage1/stage1.gu` é escrito 100% em G.O.U.L. e compila a si mesmo com determinismo bit-a-bit validado por SHA-256 (`stage2 == stage3`).
- **Memória Determinística:** zero Garbage Collector; controle explícito via stack frame dinâmico, `VirtualAlloc` e alocador de Arena (`std/goul_std.gu`).

---

## 2. Estrutura Léxica
- **Extensão oficial:** `.gu` (e pacotes de aplicação `.gap` contendo `main.gu`).
- **Comentários:** linha única com `// ...` até `\n`.
- **Identificadores:** iniciam com letra (`a-z`, `A-Z`) ou `_`, seguidos por letras, dígitos ou `_`.
- **Literais:**
  - **Inteiros decimais:** `0`, `42`, `1024` (64 bits com sinal).
  - **Inteiros hexadecimais:** `0x...` (ex.: `0x3000`, `0x80000000`).
  - **Ponto flutuante (`f64`):** literais decimais com ponto (ex.: `3.14`), processados em IEEE-754 via instruções SSE2.
  - **Strings:** `"..."` alocadas na seção `.rdata` terminadas em `0x00` (`*u8`), com suporte a escapes `\n`, `\r`, `\t` e `\0`. Strings não fechadas antes de `\n` ou EOF geram erro de compilação.
- **Operadores:**
  - Aritméticos: `+`, `-`, `*`, `/`, `%`
  - Unários: `-expr` (menos unário), `!expr` (negação lógica)
  - Lógicos com *short-circuit*: `&&`, `||`
  - Comparação: `==`, `!=`, `<`, `>`, `<=`, `>=`
  - Atribuição: `=`
  - Retorno de função: `->`

---

## 3. Sistema de Tipos
| Tipo | Largura | Descrição |
| :--- | :--- | :--- |
| `i64` | 64 bits | Inteiro com sinal (tipo padrão de registrador `RAX`). |
| `u64` | 64 bits | Inteiro sem sinal de 64 bits. |
| `u8` | 8 bits | Byte / caractere ASCII. |
| `f64` | 64 bits | Ponto flutuante IEEE-754 (operações via SSE2, trafegado em 64 bits). |
| `bool` | 64 bits | Booleano (`0` = falso, diferente de `0` = verdadeiro). |
| `*u8`, `*i64` | 64 bits | Ponteiros nativos x86-64. |
| `void` | — | Ausência de valor de retorno. |
| `struct` | `N * 8` B | Registro de campos sequenciais de 8 bytes acessados por `ptr.campo`. |
| Arrays `arr[i]` | `8` B/elem | Indexação direta sobre ponteiro/base (`*(arr + i * 8)`). |

---

## 4. Declarações, Escopo Léxico e Controle de Fluxo

### 4.1 Funções (`fn`)
```goul
fn soma(a: i64, b: i64) -> i64 {
    return a + b;
}
```
- Suporta recursão direta e mútua.
- Ponto de entrada obrigatório em executáveis: `fn main() -> i64`.

### 4.2 Variáveis (`let` / `let mut`) e Escopo Léxico
```goul
let x: i64 = 10;
let mut acc: i64 = 0;
```
- **Escopo léxico por bloco `{ ... }`:** ao entrar em um bloco, o contador de locais (`loc_cnt`) é salvo; ao sair do bloco, é restaurado, permitindo sombreamento (*shadowing*) e reuso limpo de nomes sem vazar variáveis para fora do bloco.
- **Stack Frame Dinâmico:** o compilador registra o pico de variáveis locais (`max_loc_cnt`) por função e calcula o frame alinhado a 16 bytes (`((max_loc * 8 + 128 + 15) / 16) * 16`), sem limite fixo de variáveis locais.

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

## 5. Sistema de Imports (`import` / `Alib import`)
A linguagem suporta importação modular com deduplicação automática (*include guard*):
```goul
import goul_std;
import "helper.gu";
Alib import math
```
- Ordem previsível de resolução: diretório do arquivo fonte → caminho direto → `std\<mod>.gu` → `alib\<pkg>\<pkg>.gu` / `alib\<pkg>\mod.gu` → fallback global `C:\GOUL\std\` e `C:\GOUL\alib\`.
- Pacotes genéricos oficiais em `alib/` (8 pacotes): `math`, `str`, `io`, `rand`, `time`, `term`, `log` e `mem`.
- Módulos já importados são ignorados automaticamente, evitando colisões de símbolos.
- Funções duplicadas geram erro explícito de compilação (`Duplicate function definition`), variáveis inexistentes geram `Undeclared variable` e chamadas não resolvidas geram `Unresolved function symbol`.

---

## 6. Interoperabilidade (`extern "win64"` e Win32 Dinâmico)
```goul
extern "win64" fn VirtualAlloc(addr: i64, size: i64, flType: i64, flProtect: i64) -> *u8;
```
- **IAT Nativa (`kernel32.dll`):** `ExitProcess`, `CreateFileA`, `GetFileSizeEx`, `VirtualAlloc`, `ReadFile`, `WriteFile`, `CloseHandle`, `GetCommandLineA`, `LoadLibraryA`, `GetProcAddress`.
- **Chamadas Dinâmicas (`call_win`):** qualquer função de qualquer DLL (`user32.dll`, `gdi32.dll`, `msvcrt.dll`, etc.) pode ser carregada via `LoadLibraryA` + `GetProcAddress` e invocada respeitando a Microsoft x64 ABI.

---

## 7. Convenções de Memória e Intrínsecas
- **ABI (Windows x64):**
  - Argumentos 1..4 em `RCX`, `RDX`, `R8`, `R9`; argumentos 5..10 na pilha (`[RSP+0x20..0x48]`, lidos em `[RBP+0x30..0x58]`).
  - Shadow space de 32 bytes preservado; pilha alinhada a 16 bytes antes de `CALL`.
  - Valor de retorno em `RAX`.
- **Intrínsecas de Memória:**
  - `load_u8(addr)` / `store_u8(addr, val)` — leitura/escrita de 1 byte.
  - `load_i64(addr)` / `store_i64(addr, val)` — leitura/escrita de 8 bytes.
- **Biblioteca Padrão (`std/goul_std.gu` v2.1):**
  - Fornece alocador **Arena** (`O(1)` reset/free), utilitários de **Paths**, **Strings**, **RNG** e **Units**.

---

## 8. Diagnósticos do Compilador
Erros léxicos, sintáticos e de leitura de arquivo são reportados em `stderr` no formato padronizado com código de saída `1`:
```text
[G.O.U.L. ERROR] <arquivo>:<linha>:<coluna>: <motivo>
```
Exemplos:
- `[G.O.U.L. ERROR] app.gu:12:5: Expected ';' after 'let' declaration`
- `[G.O.U.L. ERROR] app.gu:4:18: Unterminated string literal`
- `[G.O.U.L. ERROR] app.gu:1:1: Unexpected top-level token (expected 'fn', 'struct', or 'extern')`

---

## 9. Modos de Execução e Targets
- **Execução Direta (Runner):** `goul.exe entrada.gu` (compila em diretório temporário, executa e limpa o executável ao sair).
- **Compilação AOT:** `goul.exe entrada.gu saida.exe`
- **Targets no emissor (`stage1.gu`):**
  - `--target=win64` (**Estável**, padrão): PE32+ x86-64 (`.text` em `RVA 0x1000`, `.rdata` em `RVA 0x80000`).
  - `--target=linux64` (**Experimental**, emissor implementado): ELF64 x86-64.
  - `--target=atom-os` (**Experimental**, emissor implementado): binário plano *freestanding* para GEARS. A.T.O.M.

---

## 10. Matriz de Estabilidade (`v1.2.0` Estável vs. Experimental)

### Estável (Garantido em `v1.2.0`)
- Tipos primitivos: `i64`, `u64`, `u8`, `f64` (SSE2), `bool`, `*u8`, `*i64`, `void`.
- `struct`, acesso `ptr.campo` e indexação `arr[i]`.
- Operadores aritméticos (`+`, `-`, `*`, `/`, `%`), comparação (`==`, `!=`, `<`, `>`, `<=`, `>=`), unários (`-expr`, `!expr`) e lógicos com *short-circuit* (`&&`, `||`).
- `fn`, recursão, Win64 ABI até 10 parâmetros, `let`, `let mut`, `if / else`, `while`, `return`, escopo léxico por bloco e stack frame dinâmico.
- Intrínsecas `load_u8`, `store_u8`, `load_i64`, `store_i64`.
- Sistema de módulos `import` / `Alib import` com deduplicação, detecção de conflitos e fallback `C:\GOUL\`.
- `extern "win64"` + `LoadLibraryA` / `GetProcAddress` / `call_win`.
- Target `win64` (PE64) e execução direta `.gu` / `.gap`, com caminhos entre aspas/espaços na CLI.
- Compilação determinística self-hosted (`stage2 == stage3`) e diagnósticos `arquivo:linha:coluna` (incluindo `Undeclared variable` e `Unresolved function symbol`).
- Biblioteca padrão `std/goul_std.gu` (Arena, Heap, Paths, Strings, RNG, Units, CLI) e 8 pacotes genéricos `alib/` (`math`, `str`, `io`, `rand`, `time`, `term`, `log`, `mem`).

### Experimental / Planejado (Sujeito a mudanças)
- Targets `--target=linux64` (ELF64) e `--target=atom-os` (Flat Binary).
- Verificação estática de unidades físicas em tempo de compilação (`mm`, `sec`, `mm_s`, `deg_c`, `vec3<T>`) e ownership linear (`own` / `move`).
- Verificação estrita de tipos em expressões mistas.
