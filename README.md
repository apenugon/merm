<div align="center">

# `merm`

**Zero-browser, formally verified Mermaid-to-SVG engine & MCP server in one 481 KB static native binary.**

*Written in Anthropic's [Rattle](https://github.com/anthropics/rattle) &amp; verified by AnTT · Zero Chromium · Zero Node.js · Zero C/C++ · Statically linked (`ldd`: none)*

[![License](https://img.shields.io/badge/license-Apache--2.0-2f6f44)](LICENSE)
[![Built with maraca](https://img.shields.io/badge/built%20with-maraca-f5b82e)](https://github.com/apenugon/maraca)
[![maraca.dev](https://img.shields.io/badge/maraca.dev-merm-10b981)](https://maraca.dev/#/seeds/merm)
[![merm_core](https://img.shields.io/badge/merm__core-%E2%98%85%20Full%20Spec%2012%2F12-38bdf8)](https://maraca.dev/#/seeds/merm_core)
[![Static ELF](https://img.shields.io/badge/binary-444%20KB%20static%20ELF-334155)](#benchmarks)
[![Axioms](https://img.shields.io/badge/AnTT-0%20axioms%20%7C%200%20holes-a78bfa)](PROOFS.md)

<br/>

![Zero-Trust Microservice Architecture rendered by merm in 9.4 microseconds](docs/img/architecture.png)

</div>

---

## Why `merm`?

The official `mermaid-cli` (`mmdc`) boots **Node.js + Puppeteer + headless Chromium** (`~400 MB`, `864–1,069 ms` per diagram, `277 MB` RAM) just to turn 30 lines of text into an SVG.

**`merm`** compiles to a single **444 KB statically linked x86-64 Linux ELF binary** with **zero runtime dependencies**:
- **7,200× faster cold-start** than `mermaid-cli` (`0.12 ms` vs `864 ms` on `architecture.mmd`)
- **117× faster** than `node` even starting up (`0.12 ms` vs `14.04 ms`)
- **21× less memory** (`13.0 MB` peak RSS vs `277 MB`)
- **3.1–117 µs per diagram** in-process (`8,500` to `322,000` diagrams/sec)
- **Formally verified by Rattle + AnTT** (`0 axioms`, `0 proof holes`): whole-program memory-safe down to x86-64 machine bytes, backed by [`merm_core`](https://maraca.dev/#/seeds/merm_core) (**12/12 `full_spec`**, 17/17 proof mutants killed, 10/10 Couplet `ONE-LINER` uniqueness proofs) proving **XSS-free XML 1.0 escaping** and **bounded canvas geometry**. See [`PROOFS.md`](PROOFS.md) for the exact scope of what is proved vs. tested.

> [!NOTE]
> **Unofficial & Research Preview.** `merm` is an independent community project and is not affiliated with Anthropic or Mermaid.js. Upstream Rattle and AnTT are unaudited research previews with known soundness holes — see [`PROOFS.md`](PROOFS.md).

---

## Install

### Option 1: One-command install via [`maraca`](https://maraca.dev) (compiles & proves from source)
```bash
maraca install merm
# or add the verified core crate with upstream cargo-rattle (built-in maraca index):
cargo rattle add merm_core --index maraca
```

### Option 2: Download prebuilt 444 KB static x86-64 Linux binary
```bash
curl -fsSL https://github.com/apenugon/merm/releases/latest/download/merm-x86_64-linux -o merm
chmod +x merm
./merm examples/architecture.mmd -o architecture.svg
```

### Usage
```bash
# Render a file to SVG (dark theme default)
merm examples/architecture.mmd -o architecture.svg

# Pipe stdin -> stdout with light or GitHub theme
cat examples/auth_sequence.mmd | merm --theme light > auth.svg
cat examples/commerce_er.mmd   | merm --theme github > schema.svg

# Validate & check SVG size without emitting
merm examples/order_state.mmd --check

# Run as a zero-Chromium Model Context Protocol (MCP) stdio server
merm --mcp

# Built-in microbenchmark (N full parse -> layout -> SVG renders)
merm examples/architecture.mmd --bench 2000
```

### Native MCP Server (`--mcp`)

Use `merm --mcp` as a zero-Chromium, sub-millisecond Model Context Protocol (JSON-RPC 2.0 stdio, `2024-11-05` / `2025-03-26`) server for Claude Desktop, Cursor, Windsurf, and Claude Code:

```json
{
  "mcpServers": {
    "merm": {
      "command": "/usr/local/bin/merm",
      "args": ["--mcp"]
    }
  }
}
```

Exposed tools:
- **`render_mermaid_svg`** — renders `flowchart`, `sequenceDiagram`, `stateDiagram-v2`, `erDiagram`, or `classDiagram` to XSS-safe SVG (`theme`: `dark` | `light` | `github`, optional `output_path`).
- **`validate_mermaid`** — parses and lays out a Mermaid diagram in `<0.1 ms` without Chromium and reports SVG size.

---

## Showcase (All Rendered Directly by `merm`)

### Sequence Diagram (`--theme dark` &amp; `--theme light`)
<table>
  <tr>
    <td><img src="docs/img/auth_sequence.png" alt="Sequence diagram (dark theme)"/></td>
    <td><img src="docs/img/auth_sequence_light.png" alt="Sequence diagram (light theme)"/></td>
  </tr>
</table>

### State Machine (`stateDiagram-v2`), ER Diagram (`erDiagram`), &amp; Class Diagram (`classDiagram`)
<table>
  <tr>
    <td><img src="docs/img/order_state.png" alt="State machine diagram"/></td>
    <td><img src="docs/img/commerce_er.png" alt="ER diagram"/></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><img src="docs/img/compiler_class.png" alt="Class diagram"/></td>
  </tr>
</table>

---

## Benchmarks

Measured on **AMD Ryzen Threadripper PRO 9955WX** (x86-64 Linux 6.18.60) using the reproducible harness in [`bench/run_bench.sh`](bench/run_bench.sh).

### Cold-Start CLI Render (`merm` vs. `mermaid-cli` / Node.js / Chromium)

| Workload | `merm` (444 KB static ELF) | `@mermaid-js/mermaid-cli` (`mmdc`) | Speedup |
|---|---:|---:|---:|
| `examples/architecture.mmd` (12 nodes, 2 subgraphs) | **0.12 ms** (`13.0 MB` RSS) | `864.00 ms` (`277 MB` RSS) | **7,200× faster · 21× less RAM** |
| `bench/large_100.mmd` (100-node DAG) | **0.19 ms** (`13.0 MB` RSS) | `1,069.41 ms` (`277 MB` RSS) | **5,628× faster · 21× less RAM** |
| `bench/cycle_stress_200.mmd` (200 nodes, 30 cycles) | **0.29 ms** (`13.0 MB` RSS) | — | Cycle-safe, sub-millisecond |
| *Reference: `node -e "fs.readFileSync(...)"` (no rendering)* | — | `14.04 ms` (`46.7 MB` RSS) | **`merm` renders 117× faster than Node boots** |
| *Reference: bare `chromium --headless --dump-dom`* | — | `394.01 ms` (`251 MB` RSS) | — |

### In-Process Throughput (`merm <file> --bench 2000`)

| Diagram | Nodes / Type | Time / Render | Throughput | SVG Size |
|---|---|---:|---:|---:|
| `bench/small_5.mmd` | 5-node flowchart | **3.1 µs** | ~322,000 /s | 4.3 KB |
| `examples/commerce_er.mmd` | 4-entity ER schema | **5.0 µs** | ~200,000 /s | 8.1 KB |
| `examples/auth_sequence.mmd` | 4-party sequence w/ `alt`/`else` | **5.7 µs** | ~175,000 /s | 8.1 KB |
| `examples/order_state.mmd` | 7-state lifecycle (`stateDiagram-v2`) | **6.7 µs** | ~149,000 /s | 8.8 KB |
| `examples/compiler_class.mmd` | 6-class UML (`classDiagram`) | **7.9 µs** | ~126,000 /s | 10.4 KB |
| `examples/architecture.mmd` | 12-node flowchart + 2 subgraphs | **9.4 µs** | ~106,000 /s | 10.8 KB |
| `bench/medium_25.mmd` | 25-node flowchart + 3 subgraphs | **12.2 µs** | ~81,900 /s | 14.8 KB |
| `bench/xss_adversarial.mmd` | 17-node `<script>` XSS payload (`0` raw tags) | **20.4 µs** | ~49,000 /s | 18.5 KB |
| `bench/large_100.mmd` | 100-node layered DAG | **56.7 µs** | ~17,600 /s | 47.1 KB |
| `bench/cycle_stress_200.mmd` | 200-node graph w/ 30 back-edges | **116.7 µs** | ~8,560 /s | 86.5 KB |

---

## Supported Syntax

- **`flowchart` (`TD` / `TB` / `LR` / `RL` / `BT`) &amp; `graph`:** 7 node shapes (`[rect]`, `(rounded)`, `([stadium])`, `{diamond}`, `((circle))`, `[[subroutine]]`, `[(database)]`, `[/parallelogram/]`), 4 edge styles (`-->`, `-.->`, `==>`, `---`), pipe labels (`-->|label|`), chained edges (`A --> B --> C`), multi-line labels (`<br/>`), `subgraph ... end` containers, cycle-safe Sugiyama layering + barycenter crossing minimization.
- **`sequenceDiagram`:** `participant`, `actor`, `->>`, `-->>`, `->`, `-->`, self-messages, `Note left of / right of / over`, `alt / else / opt / loop / end`.
- **`stateDiagram-v2` / `stateDiagram`:** `[*]` start &amp; bullseye end states, `state "Label" as id`, labeled transitions `s1 --> s2 : trigger`.
- **`erDiagram`:** Entity attribute cards (`PK`/`FK`/`UK`) and crow's-foot relationships (`||--o{`, `||--|{`, `}o--||`, `||..o{`).
- **`classDiagram`:** Multi-compartment UML class cards and `<|--`, `*--`, `o--`, `-->`, `..>` relations.
- **Themes:** `--theme dark` (default), `--theme light`, `--theme github`.

---

## Building &amp; Verifying from Source

```bash
# Verify the 12/12 full_spec mathematical core (with proof mutation testing + Couplet)
cd crates/merm_core
maraca shake --brief --mutate
maraca audit --level full_spec

# Build, whole-program prove, and test the static ELF binary
cd ../..
maraca shake --brief
./target/maraca/merm --version
```

## License

Apache-2.0 — see [LICENSE](LICENSE). Powered by [`merm_core`](https://maraca.dev/#/seeds/merm_core) and [`maraca`](https://maraca.dev).
