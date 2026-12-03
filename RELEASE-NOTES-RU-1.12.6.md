# RUASM 1.12.6 — performance and memory qualification fix

**Date:** 2026-12-02  
**Status:** engineering candidate. Linux build, full regression, bootstrap fixed point, contract/ISA audits, restricted-PATH purity, clean-directory replay and Windows PE cross-build/static audit passed in the preparation environment. A fresh 25×7 FASM timing qualification passed. Full RSS parity is not qualified on this preparation container; native Windows PowerShell and recipient ALT Linux p11 integrated qualification remain pending.

## Scope

RUASM 1.12.6 is a performance/memory correctness slice over 1.12.5. It does not add or remove any public mnemonic or accepted operand form. The live feature interface advances to schema v35 because the compiler identity changes to 1.12.6; existing grammar/specification/semantic form contracts remain applicable.

## Implementation changes

- **EQU dependency matrix:** removed an unconditional 512 KiB clear before graph construction. Each compiler invocation processes one input file and the OS provides zero-initialized BSS; the graph now touches only actual dependency edges. This avoids faulting the entire matrix into resident memory for sparse or empty graphs.
- **Branch-cycle detection:** cycle-state snapshots include symbol values and the exact short-branch bitmap, in addition to layout size/count metadata. A repeated state is compared by exact bitmap contents rather than only the number of short branches.
- **Typed Operand IR:** each physical statement now has a 16-byte row containing two 8-byte operand nodes at offsets 0 and 8. This matches the maximum two explicit operands and the reserved array region; the node layout and emitted bytes do not change.
- **Windows PE alignment:** the source-level suffix now emits the exact 13 zero bytes required to align the current payload to the declared 512-byte FileAlignment. The normal PE build path remains source-generated; no post-build binary patching is used.

## Compatibility

- The existing 2048-symbol/EQU capacity, 2048×2048 dependency graph, Group-3 `MUL/IMUL/DIV/IDIV` r8/r16/r32/r64 forms and absolute `[disp32]` addressing are retained.
- Existing exact-byte fixtures and 10 shared FASM benchmark cases remain byte-identical.
- The compiler remains a partial x86-64 flat-binary assembler. It does not add relocatable objects, relocations, a linker, macros/modules, ABI/runtime/SDK or a complete OS toolchain.

## Verification summary

- Pinned transition-seed build: Stage1 = Stage2 = Stage3 fixed point.
- Full Linux `./test.sh`: PASS; B0 tests and 44 WP-3 negative forms: PASS.
- `./verify-evolution.sh`: PASS, including ROOT/B0 provenance, clean-directory replay, restricted-PATH purity, PE cross-build/static audit and self-compilation.
- Contract, roadmap, ISA coverage/evidence audits and unit tests: PASS.
- Self-compilation: 7 runs, median 16,239 μs, range 15,300–18,207 μs, 6 layout passes, 565 short branches, 58,089-byte output, byte-identical to shipped compiler.
- FASM 1.73.35 25×7: 10/10 paired outputs byte-identical; all 10 per-case timing comparisons are within the 5% guard; geomean RUASM/FASM = 0.91415251. The `branch-width-cycle` case is 2,610/2,561 μs (+1.91%, within guard) and still uses 9 RUASM layout passes versus 3 in FASM. `large-code` is 3,383/5,208 μs and peak RSS 384/384 KiB.
- RSS qualification on the preparation container: only 2/10 pairs had positive medians for both tools; 8/10 pairs were unavailable because GNU `time` returned zero. `bulk` was 256/128 KiB (RUASM/FASM); the same 256 KiB RUASM result was measured on the 1.12.5 baseline on this host, so this is not introduced by this release. The branch-width-cycle RUASM RSS was 128 KiB while FASM RSS was zero/unavailable. Full resource parity remains FAIL/PARTIALLY UNQUALIFIED.
- Native PowerShell/Windows tests and recipient ALT Linux p11 integrated run: NOT RUN for 1.12.6. Prior 1.12.5 results are not transferred.

## Explicit non-claims

Full FASM functional parity, full x86-64/IFORM coverage, complete RSS parity, formal L7 acceptance, OS toolchain readiness and patent freedom-to-operate are not claimed. The XED IFORM crosswalk remains empty, so total x86 implementation coverage is not calculated. Independent licence/patent legal review remains outstanding.
