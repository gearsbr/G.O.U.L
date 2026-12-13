# G.O.U.L. — GEARS. Operational & Universal Language (Especificação v0.1)

## 1. Filosofia
- **Levíssima:** binários nativos minúsculos, zero GC pesado, memória determinística.
- **Rápida:** compilação instantânea e execução nativa enxuta.
- **Fácil e Inteligente:** sintaxe limpa com chaves `{ }`, tipos à direita, inferência local de tipos e unidades físicas em tempo de compilação, e mensagens de erro didáticas.

## 2. Sistema de Tipos & Unidades Físicas (Zero-Cost)
- **Primitivos:** `i32`, `i64`, `f64`, `bool`, `void`.
- **Unidades Físicas Nativas (representadas como `f64` em runtime, verificadas 100% em compilação):**
  - `mm` (comprimento)
  - `sec` (tempo)
  - `mm_s` (velocidade = `mm / sec`)
  - `mm3_s` (fluxo volumétrico = `mm^3 / sec`)
  - `deg_c` (temperatura)
  - `deg` (ângulo)
- **Álgebra Dimensional Automática:**
  - `mm + mm -> mm`, `mm - mm -> mm`
  - `mm / sec -> mm_s`
  - `mm_s * sec -> mm`
  - `mm / mm_s -> sec`
  - `mm * f64 -> mm` (escala escalar)
  - Somar ou comparar unidades incompatíveis (ex.: `mm + deg_c`) é **erro de compilação**.
- **Tipos Espaciais:** `vec3<T>` (ex.: `vec3<mm>` para coordenadas de mesa/malha).

## 3. Memória Determinística (Stage 0)
- **Stack por padrão** para primitivos, unidades e `vec3<T>`.
- **Arenas explícitas:** `arena nome { ... }` cria uma região de memória contígua liberada em **O(1)** ao sair do bloco.
- **Ownership linear simples:** variáveis `own` transferem posse ao serem movidas; uso após `move` é erro de compilação.
