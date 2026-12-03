# RUASM — Russian assembler language and compiler

**Version:** 1.12.6 · **Target:** x86-64 · **Output:** flat-binary · **License:** MIT  
**Status:** engineering patch build; this is not a claim of full FASM parity or complete x86-64 coverage.

RUASM is an independently implemented native assembler language and self-hosting compiler. This repository contains Linux and Windows binaries, the shared source core, platform fragments, formal grammar, language specification, and a machine-readable compiler capability contract.

## Implemented 1.12.6 contract

| Property | Current value |
|---|---:|
| Target ISA | x86-64 long mode |
| Supported instruction spellings | 150 |
| Declarative ISA descriptors | 93 |
| Published operand patterns | 549 |
| No-explicit-operand instructions | 58 |
| `--features=json` schema | v35 |
| Maximum source size | 1,048,575 bytes |
| Maximum line length | 4,095 bytes |
| Maximum output size | 4,194,304 bytes |
| Intermediate representation | Statement IR v4, 8-byte record |
| Output | flat byte stream |

A mnemonic does not imply support for every architectural variant. The authoritative accepted-form inventory is returned by the running compiler through `--features=json`. The checked-in schema and example document the contract; they do not replace querying the binary that will actually be used.

Normative documents: [AI-agent contract 0.36](agent/AGENT-CONTRACT-0.36.md), [language specification 0.35](spec/RUASM-LANGUAGE-SPEC-0.35.md), [grammar 0.25](spec/grammar-0.25.ebnf), [semantics 0.31](spec/SEMANTICS-0.31.md), [feature schema v35](spec/contracts/ruasm-features-v35.schema.json), and the [AI coding guide](docs/AI-VIBECODING-GUIDE.md).

## Quick start

### Linux x86-64 / WSL

```sh
chmod +x ./bin/linux-x86_64/ruasm
./bin/linux-x86_64/ruasm --version=json
./bin/linux-x86_64/ruasm --features=json > features.json
./bin/linux-x86_64/ruasm examples/hello.asm --check --diagnostics=json
./bin/linux-x86_64/ruasm examples/hello.asm -o hello.bin --quiet
```

### Windows x86-64 (PowerShell)

```powershell
$ruasm = '.\bin\windows-x86_64\ruasm.exe'
& $ruasm --version=json
& $ruasm --features=json | Set-Content -Encoding utf8 .\features.json
& $ruasm .\examples\hello.asm --check --diagnostics=json
& $ruasm .\examples\hello.asm -o .\hello.bin --quiet
if ($LASTEXITCODE -ne 0) { throw 'RUASM compilation failed' }
```

## Verify and rebuild from the published sources

On Linux x86-64:

```sh
./scripts/verify-package.sh
./scripts/rebuild-linux.sh
./scripts/rebuild-windows-cross.sh
```

The scripts compare byte-for-byte rebuild results against the shipped Linux and Windows binaries. To regenerate the complete translation units from the shared core and the two platform wrappers first, run `./tools/compose-sources.sh`.

These procedures use the shipped RUASM binary as the compiler. The compact public distribution does not include the full set of historical seed binaries or the internal bootstrap archive; detailed reproducibility records are maintained separately in the engineering snapshot.

## Current CLI patch qualification

- Linux `./test.sh`: all functional tests and B0 bootstrap passed in the preparation environment.
- `./verify-evolution.sh`: pinned transition fixed point, restricted-PATH, PE cross-build/static audit, and self-compilation checks passed.
- FASM 1.73.35, AMD EPYC 9V74, 25×7: 10/10 shared outputs were byte-identical; 0/10 timing comparisons exceeded the 5% guard band; geometric mean RUASM/FASM was `0.91191741` (RUASM was 8.81% faster in that environment).
- Full RSS qualification on the preparation host is incomplete: 8/10 comparisons were unavailable; the only pair with positive medians measured 256/128 KiB for RUASM/FASM.
- The CLI fast-path patch has not yet been benchmarked on Intel N95/WSL2. The preceding run of the unpatched 1.12.6 binary had two timing guard-band failures; the AMD EPYC result must not be transferred to N95.
- Native Windows PowerShell tests were not run for this patch in the preparation environment; the Windows PE is unchanged from the previously built 1.12.6 artifact.

Details: [release notes](RELEASE-NOTES-RU-1.12.6.md), [CLI fast-path addendum](RELEASE-NOTES-CLI-FASTPATH-RU-1.12.6.md), and the [machine-readable manifest](RELEASE-MANIFEST-CLI-FASTPATH-1.12.6.json).

## Implementation boundaries

RUASM remains an assembler/compiler for an explicitly limited x86-64 subset. It emits flat binary, not ELF/COFF relocatable objects. This version does not provide a complete linker, macro processor, ABI/SDK, standard library, or finished OS toolchain. Complete x86-64 coverage, full FASM functional equivalence, full RSS qualification, and legal patent/FTO clearance are not claimed.

## License

MIT. See [`LICENSE`](LICENSE).
