# RUASM public distribution instructions — 1.12.10 / schema v39

- This repository is a compact public distribution. Never copy private bootstrap archives, transition seeds, internal qualification workspaces, bundled third-party assemblers or unrelated engineering records here.
- The live `--features=json` output is authoritative. Current normative documents: `agent/AGENT-CONTRACT-0.40.md`, `spec/RUASM-LANGUAGE-SPEC-0.39.md`, `spec/grammar-0.29.ebnf`, `spec/SEMANTICS-0.35.md` and `spec/contracts/ruasm-features-v39.schema.json`.
- The shared core is `src/core/ruasm-core.asm`; platform fragments are under `src/platform/`; generated complete sources are under `src/generated/`.
- Shipped binaries: `bin/linux-x86_64/ruasm` and `bin/windows-x86_64/ruasm.exe`.
- Query `--version=json` and `--features=json` before generating code. Never infer support for an operand form from a mnemonic name.
- Keep exact-byte fixtures for changed encodings. After source edits, run `tools/compose-sources.sh`, `scripts/verify-package.sh`, `scripts/rebuild-linux.sh` and `scripts/rebuild-windows-cross.sh` where applicable.
- Do not claim complete x86-64 coverage, full FASM equivalence, complete OS readiness, formal L7 acceptance or patent/FTO clearance.
