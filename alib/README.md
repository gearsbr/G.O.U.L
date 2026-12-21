# Alib — Biblioteca Modular Oficial do G.O.U.L.

A **Alib** é o sistema nativo de pacotes reutilizáveis do **G.O.U.L.** — funciona como uma biblioteca modular embutida, importada diretamente no código `.gu` com `Alib import <pacote>` (ou `alib import <pacote>`), sem depender de gerenciadores externos ou internet.

## Pacotes Genéricos Incluídos (`v1.2.0`)

| Pacote | Arquivo | O que faz | Principais funções |
| :--- | :--- | :--- | :--- |
| **`math`** | `alib/math/mod.gu` | Matemática inteira e trigonometria em ponto fixo (`[-1000, 1000]`) | `math_abs`, `math_min`, `math_max`, `math_clamp`, `math_lerp`, `math_pow`, `math_gcd`, `math_isqrt`, `math_sin_deg`, `math_cos_deg`, `math_atan2_deg`, `math_hash2` |
| **`str`** | `alib/str/mod.gu` | Manipulação básica de strings ASCII | `alib_str_len`, `alib_str_eq`, `alib_to_upper`, `alib_to_lower` |
| **`io`** | `alib/io/mod.gu` | Saída simples no console e checagem de arquivos | `io_print`, `io_file_exists` |
| **`rand`** | `alib/rand/mod.gu` | Gerador determinístico de números pseudoaleatórios | `rand_next`, `rand_range` |
| **`time`** | `alib/time/mod.gu` | Contador de tempo nativo e pausas em milissegundos | `time_tick_ms`, `time_sleep_ms` |
| **`term`** | `alib/term/mod.gu` | Console VT100 e buffer ANSI zero-alloc (256 cores / RGB 24-bit) | `term_stdout`, `term_enable_vt100`, `term_buf_push`, `term_buf_str`, `term_buf_int`, `term_buf_fg256`, `term_buf_rgb`, `term_buf_reset`, `term_buf_home`, `term_buf_clear`, `term_buf_hide_cursor`, `term_buf_show_cursor`, `term_flush` |
| **`log`** | `alib/log/mod.gu` | Logger nativo simples em arquivo | `log_open`, `log_write`, `log_writeln`, `log_close` |
| **`mem`** | `alib/mem/mod.gu` | Alocação virtual Win64 e leitura/escrita `u32` | `mem_alloc`, `mem_free`, `mem_zero`, `mem_store_u32`, `mem_load_u32` |

## Exemplo de Uso
```goul
Alib import math
Alib import term

fn main() -> i64 {
    let s: i64 = math_sin_deg(90); // 1000
    let c: i64 = math_cos_deg(0);  // 1000
    if s == 1000 && c == 1000 {
        return math_clamp(math_lerp(10, 50, 80), 0, 100); // 42
    }
    return -1;
}
```
