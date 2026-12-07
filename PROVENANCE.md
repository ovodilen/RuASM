# RUASM 1.12.10 — public provenance and reproducibility scope

This compact public distribution publishes the RUASM 1.12.10 Linux and Windows binaries, shared core and platform source fragments, generated source units, current feature schema/example, language grammar/specification/semantics, AI-agent contract and selected exact-byte fixtures.

The current engineering build record verifies the pinned RUASM 1.11.5 transition seed through Stage1 → Stage2 → Stage3 fixed point. The recipient subsequently reported a native Windows Stage1/Stage2 fixed point and complete required Windows test suite; the summary is included in `RELEASE-NOTES-RU-1.12.10.md`. The compact public repository does not include all historical seed binaries, internal audit workspaces or complete private qualification evidence; those remain in the private engineering repository.

FASM is an external differential oracle and is not part of the production compiler build/bootstrap chain. The new three-operand IMUL fixture matches FASM 1.73.35 and GNU `as --64`/`objcopy` for that fixture only. This does not establish full FASM parity or global x86-64 coverage.

The public package does not claim complete x86-64 coverage, current-version speed/RSS parity, measured AI-agent reliability gains, a complete object/linker/ABI/SDK pipeline, operating-system readiness or patent freedom-to-operate. Provenance records are not a legal FTO opinion.
