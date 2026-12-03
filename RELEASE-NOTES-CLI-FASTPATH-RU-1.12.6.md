# RUASM 1.12.6 — Linux CLI fast-path addendum

**Date:** 2026-12-02  
**Package type:** engineering patch package based on RUASM 1.12.6; compiler identity remains `1.12.6`.  
**Scope:** Linux command-line input/timing overhead only. No grammar, accepted instruction form, feature schema, core encoding, or Windows runtime changes.

## Changes

1. For a non-empty regular input file, the Linux CLI reads the `st_size` reported by `fstat` and consumes exactly that many bytes. It retains the existing 1 MiB boundary, retries interrupted reads, and rejects an unexpected early EOF. This avoids the final extra `read` whose only purpose was to observe EOF.
2. Zero-length files and non-regular inputs (for example, FIFOs) retain the original read-until-EOF path. The existing path identity check and the exclusive temporary-file + `fchmod` + write + close + atomic `rename` output-publication sequence are unchanged.
3. With `--quiet`, the CLI skips the two `clock_gettime` calls because timing statistics are not emitted.
4. The one-shot Linux CLI no longer explicitly closes the input descriptor after reading; the kernel closes it at process exit. Output descriptors are still closed before atomic publication.

The optimization is confined to `platform/linux/ruasm-suffix.asm`. The shared compiler core and Windows platform suffix are unchanged. The Windows PE cross-build remains byte-identical to the preceding 1.12.6 artifact.

## Verification

- `./tools/compose-sources.sh` + `./build.sh`: PASS. Stage1, Stage2 and Stage3 are a byte-identical fixed point.
- `./test.sh`: PASS, including the full Linux suite, B0 tests, WP-3 negative forms, source-size boundary, output-preservation checks and contract/ISA checks.
- `./verify-evolution.sh`: PASS, including ROOT/B0 provenance, pinned-transition fixed point, restricted-PATH build, focused regressions, PE build/static audit and self-compilation.
- Additional CLI checks: empty regular file and FIFO input fallback: PASS.
- `./windows/build-cross.sh`: PASS; PE32+ AMD64 size 62,976 bytes; SHA-256 remains `1037e3e983be85db99e4d08a2801bd52bd3a4a89b2ac677cc31ed2a0a385f2b2`.
- Native PowerShell/Windows execution was not performed in this preparation environment. The Windows executable is unchanged, but the recipient should still run `windows/verify-all.ps1` after extraction.

## FASM 1.73.35 25×7 benchmark — preparation host

Host: AMD EPYC 9V74, Linux x86-64. This is not the recipient's Intel N95/WSL2 system.

- 10/10 shared outputs are byte-identical to FASM.
- RUASM image: 58,267 bytes; FASM image: 120,512 bytes.
- Per-case timing failures: 0/10; geometric mean RUASM/FASM = `0.91191741` (RUASM 8.81% faster in aggregate on this host).
- The complete benchmark command exited with code 8 because RSS qualification was incomplete on this host: 2/10 comparisons had positive medians, 8/10 were unavailable, and the one measured comparison `bulk` was 256 KiB RUASM / 128 KiB FASM. The same `bulk` result was observed on the previous baseline in this preparation environment. This is not a claim of full RSS parity.

The user's preceding Intel N95 run of the unpatched 1.12.6 binary reported two timing failures (`branch-width-cycle` +6.09%, `tiny` +13.15%) and RSS PASS. **This patched binary has not yet been benchmarked on Intel N95.** The AMD-host timing result must not be substituted for that target-host qualification, and this addendum does not claim that the two Intel N95 timing failures are fixed.

## Build identity

| Artifact | Size | SHA-256 |
|---|---:|---|
| `ruasm` | 58,267 bytes | `c74c43baffe882325a77dcb727bf5257ddd039d03dfd1b1d67c45c85cd642324` |
| `ruasm.asm` | 238,273 bytes | `186f6b74c9d5e4a3af5af9f70811263f15cb73ee2cafb6604901234bdb3092de` |
| `windows/build/ruasm.exe` | 62,976 bytes | `1037e3e983be85db99e4d08a2801bd52bd3a4a89b2ac677cc31ed2a0a385f2b2` |

The live feature schema remains v35. This is a CLI engineering patch, not a claim of complete FASM functional parity, full x86-64 coverage, formal L7 acceptance, or patent freedom-to-operate.

## Reproduction on the target machine

From the extracted project root in ALT Linux/WSL:

```sh
RUNS=25 ROUNDS=7 ./validation/benchmark-fasm.sh
```

This runs the full timing and RSS gate. Preserve `bench/results/latest-meta.txt`, `latest.csv`, `latest-samples.csv`, and `latest-rss-samples.csv` when reporting the result. Do not use `SPEED_ONLY=1` as a substitute for the full gate.
