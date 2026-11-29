# RUASM public-package agent instructions — 1.11.5 / schema v30

- This repository is the compact public distribution. Do not copy private qualification archives, transition seeds, internal audit workspaces, third-party assemblers or unrelated engineering records into it.
- The current compiler contract is `--features=json` schema v30. The current normative documents are `agent/AGENT-CONTRACT-0.30.md`, `spec/RUASM-LANGUAGE-SPEC-0.30.md`, and `spec/contracts/ruasm-features-v30.schema.json` with its example JSON.
- The shipped binaries are `bin/linux-x86_64/ruasm` and `bin/windows-x86_64/ruasm.exe`.
- The shared core is `src/core/ruasm-core.asm`; host fragments are under `src/platform/`; complete generated sources are under `src/generated/`.
- Current capacity: 1,048,575 source bytes and 4,194,304 output bytes. Statement IR v4 uses 8-byte records with a 20-bit source offset, 8-bit kind and 8-bit ISA index.
- Query the exact binary with `--version=json` and `--features=json` before generating source. Never infer support for an operand form from a mnemonic name.
- Do not claim complete x86-64, full FASM equivalence, patent clearance, or OS readiness. The public package does not contain the complete historical bootstrap evidence; see `PROVENANCE.md`.
- After source changes, run `tools/compose-sources.sh`, `scripts/rebuild-linux.sh`, `scripts/rebuild-windows-cross.sh`, `scripts/verify-package.sh`, and `scripts/update-checksums.sh` where the corresponding host tools are available. Native Windows verification remains a separate recipient-side check.