# RUASM — Russian assembler language and compiler

**Version:** 1.12.10 · **Target:** x86-64 · **Output:** flat-binary · **License:** MIT  
**Status:** engineering candidate with Linux validation and recipient-run native Windows qualification; full FASM parity and complete x86-64 coverage are not claimed. The checked-in public binaries still need rebuilding from the synchronized schema-v40 source; the update remains draft until then.

RUASM is an independently implemented native assembler language and self-hosting compiler. It is designed as a predictable low-level language with versioned grammar and semantics, a machine-readable capability contract, stable diagnostic codes, and exact encoding fixtures. The goal is to reduce errors and repair cycles in systems programming, including AI-agent workflows. An agent productivity advantage remains a hypothesis to be measured, not an established comparative result.

## Implemented 1.12.10 contract

| Property | Value |
|---|---:|
| Target ISA | x86-64 long mode |
| Supported instruction spellings | 152 |
| Published operand patterns | 579 |
| Declarative ISA descriptors | 93 |
| No-explicit-operand instructions | 58 |
| `--features=json` schema | v40 |
| Maximum source size | 1,048,575 bytes |
| Maximum line length | 4,095 bytes |
| Maximum output size | 4,194,304 bytes |
| Intermediate representation | Statement IR v4, 8-byte record |
| Output | flat byte stream |

A mnemonic does not imply support for every architectural variant. The authoritative accepted-form inventory is returned by the running compiler through `--features=json`; the checked-in schema and example document that contract but do not replace querying the actual binary.

Normative documents: [AI-agent contract 0.40](agent/AGENT-CONTRACT-0.40.md), [language specification 0.39](spec/RUASM-LANGUAGE-SPEC-0.39.md), [grammar 0.29](spec/grammar-0.29.ebnf), [semantics 0.35](spec/SEMANTICS-0.35.md), [JSON Schema v40](spec/contracts/ruasm-features-v40.schema.json), and the [AI coding guide](docs/AI-VIBECODING-GUIDE.md).

## 1.12.10 changes: IMUL and port I/O

Adds `IMUL dst,src,imm` forms for r16/r32/r64. A register source must match the destination width; memory source width is inferred from the destination. It selects `6B /r ib` when sign-extended imm8 preserves the value, otherwise `69 /r iw` or `69 /r id`. A full r64 immediate is limited to signed imm32. Existing two-operand and one-operand Group-3 IMUL forms are retained; non-standard `imul rax,5` is rejected.

All 12 base `IN`/`OUT` forms are added: AL/AX/EAX with an `imm8` port or DX. `tests/io-ports-v1.asm` is the exact-byte fixture for all 12 forms; unsupported widths, operand kinds and out-of-range ports are rejected. The 82-byte IMUL golden fixture is byte-identical across RUASM, FASM 1.73.35 and GNU `as --64`/`objcopy`. These are narrow differential checks, not proof of full parity.

## Quick start

### Linux x86-64 / WSL

```sh
chmod +x ./bin/linux-x86_64/ruasm
./bin/linux-x86_64/ruasm --version=json
./bin/linux-x86_64/ruasm --features=json
./bin/linux-x86_64/ruasm examples/hello.asm --check --diagnostics=json
./bin/linux-x86_64/ruasm examples/hello.asm -o hello.bin --quiet
```

### Windows x86-64 (PowerShell)

```powershell
$ruasm = '.\bin\windows-x86_64\ruasm.exe'
& $ruasm --version=json
& $ruasm --features=json
& $ruasm .\examples\hello.asm --check --diagnostics=json
& $ruasm .\examples\hello.asm -o .\hello.bin --quiet
if ($LASTEXITCODE -ne 0) { throw 'RUASM compilation failed' }
```

## Verify and rebuild from the published sources

On Linux x86-64:

```sh
./scripts/verify-package.sh
./tools/compose-sources.sh
./scripts/rebuild-linux.sh
./scripts/rebuild-windows-cross.sh
```

The scripts compare byte-for-byte rebuild results against the shipped Linux and Windows binaries. The compact public distribution uses the shipped RUASM as its compiler and does not include the full historical bootstrap chain; detailed reproducibility evidence remains in the private engineering repository.

## 1.12.10 verification summary

- Linux `./test.sh`, bootstrap/self-host fixed point, contract/ISA/evidence audits and `./verify-evolution.sh`: PASS in the preparation validation environment.
- Windows PE32+ cross-build and static audit: PASS in the preparation environment.
- Native Windows build/self-host and the required `windows/test.ps1` suite: PASS according to the recipient-provided 2026-12-07 transcript; fixed point: 66,048 bytes, SHA-256 `f4ffaa86f092e80c94e02d60b721d716037f1db54d24f373c13b00bc932e5569`.
- New IMUL fixture: RUASM, FASM 1.73.35 and GNU `as`/`objcopy` emitted the same 82 bytes.
- A fresh 25×7 FASM timing/RSS benchmark for RUASM 1.12.10 has not been run. Results from previous versions are not transferred.

## Implementation boundaries

RUASM remains an assembler for an explicitly limited x86-64 subset. It emits flat binary, not relocatable ELF/COFF objects. A complete linker, ABI/SDK, standard library and finished OS toolchain are not yet implemented. The XED IFORM crosswalk is incomplete, so total ISA coverage is not calculated. Full FASM parity, universal speed/compactness superiority, measured AI-agent productivity gains and legal patent/FTO clearance are not claimed.

## License

MIT. See [`LICENSE`](LICENSE).
