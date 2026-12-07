# RUASM 1.12.10 — release notes

**Date:** 2026-12-07. **Status:** engineering candidate.

## Main change

Adds standard three-operand `IMUL dst,src,imm` forms for r16/r32/r64. A register source must match the destination width; memory width is inferred from the destination. The encoder selects short `6B /r ib` when sign-extended imm8 preserves the value, otherwise full `69 /r iw` or `69 /r id`. Full r64 immediates are limited to signed imm32. Existing two-operand and one-operand Group-3 forms are retained. `imul rax,5` remains unsupported.

The new 82-byte fixture is byte-identical across RUASM, FASM 1.73.35 and GNU `as --64`/`objcopy`.

## Synchronized contracts

- Feature schema v39.
- Grammar 0.29.
- Language Spec 0.39.
- Semantics 0.35.
- Agent Contract 0.40.
- 150 instruction spellings, 567 published operand patterns, 93 declarative descriptors.

## Verification

- Linux build, full regression, bootstrap/self-host fixed point, contract/ISA/evidence audits and evolution verification: PASS.
- Windows PE cross-build/static audit: PASS.
- Native Windows build/self-host and required PowerShell tests: PASS according to the recipient-provided 2026-12-07 transcript; fixed point 66,048 bytes, SHA-256 `f4ffaa86f092e80c94e02d60b721d716037f1db54d24f373c13b00bc932e5569`.
- New IMUL form was checked against FASM/GNU `as` on the golden fixture.

## Limitations

A fresh FASM speed/RSS benchmark for 1.12.10 has not been run. Complete x86-64 coverage, full FASM equivalence, demonstrated AI-agent advantage, a finished OS toolchain and legal patent freedom-to-operate are not claimed. See `PROVENANCE.md` and `spec/`.
