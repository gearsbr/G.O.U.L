# Alib — Biblioteca Modular Oficial do G.O.U.L.

A **Alib** é o sistema nativo de pacotes reutilizáveis do **G.O.U.L.** — funciona como uma biblioteca modular embutida, importada diretamente no código `.gu` com `Alib import <pacote>` (ou `alib import <pacote>`), sem depender de gerenciadores externos ou internet.

## Pacotes Genéricos Incluídos (`v1.0.0`)

| Pacote | Arquivo | O que faz | Principais funções |
| :--- | :--- | :--- | :--- |
| **`math`** | `alib/math/mod.gu` | Matemática inteira de uso geral | `math_abs`, `math_min`, `math_max`, `math_clamp`, `math_lerp`, `math_pow`, `math_gcd` |
| **`str`** | `alib/str/mod.gu` | Manipulação básica de strings ASCII | `alib_str_len`, `alib_str_eq`, `alib_to_upper`, `alib_to_lower` |
| **`io`** | `alib/io/mod.gu` | Saída simples no console e checagem de arquivos | `io_print`, `io_file_exists` |
| **`rand`** | `alib/rand/mod.gu` | Gerador determinístico de números pseudoaleatórios | `rand_next`, `rand_range` |
| **`time`** | `alib/time/mod.gu` | Contador de tempo nativo e pausas em milissegundos | `time_tick_ms`, `time_sleep_ms` |

## Exemplo de Uso
```goul
Alib import math
alib import rand

fn main() -> i64 {
    let x: i64 = math_clamp(math_lerp(10, 50, 80), 0, 100); // 42
    return x;
}
```
