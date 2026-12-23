# Formal Verification & Trust Boundaries (`PROOFS.md`)

`merm` is compiled by Anthropic's **Rattle** compiler and machine-checked by **AnTT** with **0 admitted axioms** and **0 proof holes**. In the spirit of honest formal-verification reporting, this document clearly separates what is **mathematically proved** from what is **tested** and what remains in the **trusted computing base (TCB)**.

---

## 1. What Is Mathematically Proved (AnTT, 0 Axioms, 0 Holes)

### A. Whole-Program Binary Safety (`merm` static x86-64 ELF)
The entire `merm` binary (all 5 parsers, Sugiyama layout engine, SVG emitter, and CLI driver) passes Rattle's whole-program `proved = true` verification (`maraca shake`):
- **Zero buffer overflows / out-of-bounds array or slice accesses** across every parser, layout pass, and SVG byte emitter.
- **Zero integer overflows, underflows, or divide-by-zero traps** across all coordinate, dimension, and buffer arithmetic.
- **Memory safety and absence of undefined behavior** down to the emitted x86-64 ELF machine code under Rattle's formal x86-64 + Linux syscall model.
- **Zero external C/C++/Node/Chromium dependencies** (`ldd target/maraca/merm` → `statically linked`, 444 KB).

### B. Full Value-Level Functional Specifications (`merm_core`, 12/12 `full_spec`)
[`merm_core`](https://maraca.dev/#/seeds/merm_core) is verified at the highest tier (**★ Fully Spec-Verified (`full_spec`)**, 17/17 proof mutants killed = 100%, 10/10 Couplet `ONE-LINER` uniqueness proofs, 0 axioms, 0 holes):
1. **XSS-free XML 1.0 escaping (`is_xml_safe_byte`, `xml_escaped_byte_len`):**
   - Proved theorem `xml_safe_implies_len_one`: any byte emitted verbatim is guaranteed `<= 255`, never `<`, `>`, `&`, `"`, `'`, and never an invalid XML 1.0 control byte (`< 32` other than `\t`, `\n`, `\r`).
   - Proved theorem `xml_escaped_len_bounded`: every escaped byte expands to at most `6` bytes (`&quot;` / `&#x27;`), bounding SVG output expansion to `O(6N)`.
2. **Finite bounded SVG canvas (`clamp_canvas_dim`):**
   - Proved theorem `canvas_clamp_always_bounded`: emitted canvas dimensions are always strictly within `[120..=32768]`, preventing SVG coordinate bombs.
3. **Proportional glyph metrics & shape bounding boxes (`glyph_width_px`, `node_box_dims`):**
   - Exact functional equivalence between Rattle code and AnTT value-level specifications for all 7 Mermaid node shapes.
4. **Layout geometry & cycle-safe bounds (`dag_layer_bound`, `boxes_non_overlapping`, `box_within_viewbox`, `subgraph_contains_node`, `seq_lifeline_x`, `bezier_midpoint_x`):**
   - Proved theorem `seq_lifelines_monotone`: sequence participant lifelines are strictly monotonically increasing for any positive column spacing.
   - Proved theorem `bezier_midpoint_symmetric`: Bézier control midpoints are commutative (`mid(x1, x2) ≡ mid(x2, x1)`).

---

## 2. What Is Tested (Not Formally Proved End-to-End)

- **Mermaid grammar completeness & aesthetic quality:** Mermaid.js has a large, evolving ad-hoc grammar. `merm` covers the core subsets of `flowchart`/`graph`, `sequenceDiagram`, `stateDiagram-v2`, `erDiagram`, and `classDiagram` verified by unit tests, stress/cycle tests (200-node cyclic graphs), XSS adversarial tests (`bench/xss_adversarial.mmd`), and visual Chromium screenshot verification (`docs/img/*.png`).
- **End-to-end visual non-overlap for arbitrary complex subgraphs:** `merm_core` proves the algebraic non-overlap/containment predicates and layout limits, while full visual layout quality across complex multi-subgraph diagrams is validated by rendering tests.
- **File/stdin/stdout syscalls:** Marked `#[unconfined]` in `src/main.rt` (OS I/O outside pure functional contracts).

---

## 3. Trusted Computing Base (TCB)

- Upstream **Rattle** (`0.1.0`) and **AnTT** are unaudited research previews with known soundness holes. Do not rely on `merm`'s formal proofs as a security boundary against untrusted inputs in high-assurance production until upstream Rattle/AnTT complete formal soundness audits.
- You can verify everything locally with your own locally bootstrapped Rattle checkout:
  ```bash
  maraca shake --brief --mutate   # in crates/merm_core
  maraca shake --brief            # in repo root
  ```
