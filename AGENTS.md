# RUASM public repository instructions — 1.12.6 / schema v35

- The public repository is a compact distribution. Do not copy private bootstrap archives, transition seeds, internal qualification workspaces, bundled third-party assemblers, or unrelated engineering records into it.
- The live `--features=json` output is authoritative. The current schema is v35; normative documents are `agent/AGENT-CONTRACT-0.36.md`, `spec/RUASM-LANGUAGE-SPEC-0.35.md`, `spec/grammar-0.25.ebnf`, and `spec/SEMANTICS-0.31.md`.
- The shared core is `src/core/ruasm-core.asm`; host code is under `src/platform/`; generated complete sources are under `src/generated/`.
- The shipped binaries are `bin/linux-x86_64/ruasm` and `bin/windows-x86_64/ruasm.exe`.
- Query `--version=json` and `--features=json` before generating code. Never infer support for an operand form from a mnemonic name.
- Keep exact-byte fixtures for changed encodings. After source edits, run `tools/compose-sources.sh`, `scripts/verify-package.sh`, `scripts/rebuild-linux.sh`, and `scripts/rebuild-windows-cross.sh` where applicable.
- Do not claim complete x86-64 coverage, full FASM equivalence, complete OS readiness, completed L7 acceptance, or patent/FTO clearance.
