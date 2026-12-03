# RUASM 1.12.6 — provenance and reproducibility scope

This compact public distribution publishes the RUASM 1.12.6 Linux and Windows compiler binaries, shared source core, platform-specific source fragments, generated translation units, current feature schema/example, language specification, and selected exact-byte regression fixtures.

The current engineering build record states that the compiler was rebuilt from the pinned RUASM 1.11.5 transition seed and reached a byte-identical Stage1 → Stage2 → Stage3 fixed point. The ROOT SEED 1.0.8 record is scoped to reproducing its own historical source/binary and building the legacy Stage0; it is not represented as an independent root for the current compiler.

The compact public package intentionally omits the historical seed binaries, internal audit workspaces, full qualification samples, and the complete private bootstrap archive. Consequently, this repository alone is not the complete bootstrap-evidence package. The detailed engineering record is retained separately.

The current CLI fast-path patch is an engineering candidate. Its AMD EPYC timing result does not qualify Intel N95/WSL2 performance; the target-host rerun remains pending. Full FASM parity, complete x86-64 coverage, formal L7 acceptance, and legal patent/FTO clearance are not claimed.
