# RUASM Language Specification 0.39

**Compiler baseline:** RUASM 1.12.10  
**Specification version:** 0.39  
**Target mode:** x86-64, flat binary  
**Status:** normative description of the implemented source subset; not a complete x86-64 assembler specification.

**Canonical grammar:** `spec/grammar-0.29.ebnf` is the canonical EBNF for this release. It records the two-operand `IMUL` register/memory production and adds the three-operand immediate production; the remaining accepted forms are specified in this document and in the executable feature schema v40.

This document is intentionally narrower than the long-term RUASM design. A construct is *implemented* only when the current compiler accepts it, emits defined output, and has a regression test. Proposed procedures, macros, modules, sections, ABI declarations, object files and linker directives are not part of this language version.

The compiler's executable capability report is `ruasm --features=json`. Its top-level `schema_version` is currently `39`. This specification explains the source language; the running compiler remains the final authority for accepted operand forms.


## Bit-test and bit-modification instructions (BT/BTS/BTR/BTC)

The current compiler retains the following forms for each mnemonic `bt`, `bts`, `btr` and `btc`:

- `r16/r32/r64, r16/r32/r64` with matching operand widths;
- `r16/r32/r64, imm8`;
- `[base+index*scale+disp], r16/r32/r64`, with memory width inferred from the source register.

The register-register and memory-register encodings are `0F A3 /r` (`BT`), `0F AB /r` (`BTS`), `0F B3 /r` (`BTR`) and `0F BB /r` (`BTC`). Register-immediate encodings use `0F BA /4 ib` (`BT`), `/5` (`BTS`), `/6` (`BTR`) and `/7` (`BTC`). Operand-size prefix `66` selects 16-bit operands; `REX.W` selects 64-bit operands; REX.R/REX.B/REX.X are used where required by register and memory addressing.

Immediate values must be in `0..255`; out-of-range values produce `E_RANGE`. Width mismatches, byte-register operands, memory-immediate forms, and LOCK-prefixed forms are rejected. This release does not accept `LOCK` for these instructions. Compilation failures must leave any prior output file unchanged.

Memory bit-string forms use the x86 architectural bit-string addressing semantics: the processor uses the register bit index to select a bit within the operand-sized element and adjusts the effective memory address for indexes outside that element. RUASM emits the requested base/index/displacement address and the register bit index without rewriting it. This is distinct from register-destination forms, for which the bit index is reduced to the destination width by the processor.

The feature API publishes this scope as `instructions.bit_operations` in schema v39. The object is intentionally explicit about unsupported `LOCK` and memory-immediate forms.

## 1. Compilation model

RUASM reads one source file and emits one flat byte stream. Source statements are processed in order. Labels and `equ` definitions emit no bytes; `db`, `dw`, `dd`, `dq` and instructions emit bytes at the current output offset.

The compiler executable is a native Linux ELF64 or Windows PE32+ program. These host executable formats are not output object formats. The compiled program output is `flat-binary`; it is not a relocatable ELF object, PE/COFF object or linked executable.

The same physical parser/encoder implementation is stored in `core/ruasm-core.asm`; Linux and Windows host layers provide startup, command-line handling and system I/O.

## 2. Source file and lexical rules

| Property | Current limit / rule |
|---|---|
| Maximum source size | 1048575 bytes |
| Maximum source line | 4095 bytes |
| Maximum lexical token | 65 bytes (including a label colon) |
| Maximum symbol name | 63 bytes |
| Maximum symbols | 2048 |
| Maximum output | 4194304 bytes |
| Maximum layout stabilization | 2048 iterations |
| Case sensitivity | Yes |
| Statements per line | One |

LF and CRLF line endings are accepted. A CR byte is skipped while reading a line. Spaces and horizontal tabs are separators. The semicolon `;` starts a comment; text after it is ignored. Blank lines and full-line comments are valid.

Source keywords and register names are case-sensitive. Use lowercase instruction mnemonics, lowercase `db`, `dw`, `dd`, `dq` and `equ`, and lowercase register names. The compiler is case-sensitive; `EQU` is rejected. Symbol names are case-sensitive and must be ASCII identifiers beginning with a letter or underscore and continuing with letters, digits or underscores, up to 63 bytes total. All fixed-table mnemonics and all exact SETcc/CMOVcc spellings (including `setz`, `setnz`, `cmovz` and `cmovnz`), the `db`, `dw`, `dd`, `dq` and `equ` directives, and register names are reserved and cannot be declared as labels or EQU names. Non-ASCII identifier bytes and other invalid identifier forms are rejected with `E_IDENTIFIER`.

A statement must occupy one physical line. Do not put an instruction after a label on the same line. Alpha3 explicitly rejects such trailing text; Alpha2 silently ignored it.

Canonical examples:

```asm
; comment
entry:
    mov rax, 42
    add rax, +1 ; inline comment
    ret

LIMIT equ (1<<8)-1
db 0x52, 0x41, 0x53, 0x4d, LIMIT
```

## 3. Statements

### 3.1 Labels

A label is a valid, non-reserved symbol followed by `:` and placed alone on its line (an optional comment may follow). Its value is the current byte offset from the beginning of the flat output. A symbol may be declared only once across labels and EQU definitions; a repeated declaration is `E_DUPLICATE_SYMBOL`.

```asm
entry:
    nop
```

A label is a branch target, a memory/immediate expression symbol, or both. Labels and EQU names occupy one shared namespace. Repeated declarations and collisions with EQU symbols are rejected with `E_DUPLICATE_SYMBOL`.

### 3.2 `equ`

`name equ expression` binds an integer expression to a symbol and emits no bytes. `equ` is lowercase and the expression must be written as one token without internal whitespace.

```asm
PAGE_SIZE equ 4096
MASK equ (1<<8)-1
NEXT equ BASE+16
```

Forward `equ` dependencies are resolved during layout stabilization. Circular definitions must be avoided. In particular, do not rely on a circular dependency that happens to stabilize at zero.

### 3.3 Integer data directives

The compiler supports `db`, `dw`, `dd` and `dq`. Each directive emits one or more unsigned integer elements. Each element is a comma-separated expression, and each value must fit the exact width of the directive. The compiler rejects out-of-range values with `E_RANGE`; it never silently truncates them. Output is little-endian.

| Directive | Width | Accepted value range | Emission |
|---|---:|---:|---|
| `db` | 1 byte | 0..255 | least-significant byte first |
| `dw` | 2 bytes | 0..65535 | little-endian 16-bit |
| `dd` | 4 bytes | 0..4294967295 | little-endian 32-bit |
| `dq` | 8 bytes | 0..18446744073709551615 | little-endian 64-bit |

```asm
db 0x52, 0x41, 0x53, 0x4d
dw 0x1234, 65535
dd 0x89abcdef, 4294967295
dq 0x0123456789abcdef, 18446744073709551615
```

All four directives accept expressions and forward-resolved `equ` symbols. Empty list elements, a trailing comma, a missing comma and values outside the directive's range are errors. These directives do not implement strings, character literals, repetition, alignment or binary-file inclusion.

## 4. Expressions

Expressions are contiguous tokens: do not put spaces inside an expression. Supported literals are decimal integers and hexadecimal integers with `0x` or `0X` prefix. Hexadecimal digits may be uppercase or lowercase. Symbols may be used as values.

Supported operators, from lowest to highest precedence:

| Precedence | Operators | Associativity |
|---:|---|---|
| 1 | `\|` | left |
| 2 | `&` | left |
| 3 | `<<`, `>>` | left; equal precedence |
| 4 | `+`, `-` | left; equal precedence |
| 5 | unary `+`, unary `-` | prefix |
| 6 | parentheses | grouping |

Examples:

```asm
A equ (1<<4)|3
B equ A-1
C equ +B
```

Multiplication, division, remainder, bitwise XOR, bitwise complement, exponentiation and string/character literals are not supported. Values are unsigned 64-bit bit patterns. Decimal and hexadecimal literals must fit `0..2^64-1`; otherwise the compiler returns `E_RANGE`. Unary negation, addition and subtraction wrap modulo `2^64`. Thus `0xffffffffffffffff+1` is zero and `0-1` is `0xffffffffffffffff`. Shift counts must be in `0..63`; an out-of-range count is rejected with `E_RANGE`. A left shift is also rejected with `E_RANGE` if set bits would be discarded. Right shift is logical.

## 5. Registers and memory operands

RUASM Beta7 recognizes four general-purpose register width classes. The numbers in parentheses are the architectural register encoding indices, shared by the four classes:

| Index | r64 | r32 | r16 | r8 |
|---:|---|---|---|---|
| 0 | `rax` | `eax` | `ax` | `al` |
| 1 | `rcx` | `ecx` | `cx` | `cl` |
| 2 | `rdx` | `edx` | `dx` | `dl` |
| 3 | `rbx` | `ebx` | `bx` | `bl` |
| 4 | `rsp` | `esp` | `sp` | `spl` |
| 5 | `rbp` | `ebp` | `bp` | `bpl` |
| 6 | `rsi` | `esi` | `si` | `sil` |
| 7 | `rdi` | `edi` | `di` | `dil` |
| 8 | `r8` | `r8d` | `r8w` | `r8b` |
| 9 | `r9` | `r9d` | `r9w` | `r9b` |
| 10 | `r10` | `r10d` | `r10w` | `r10b` |
| 11 | `r11` | `r11d` | `r11w` | `r11b` |
| 12 | `r12` | `r12d` | `r12w` | `r12b` |
| 13 | `r13` | `r13d` | `r13w` | `r13b` |
| 14 | `r14` | `r14d` | `r14w` | `r14b` |
| 15 | `r15` | `r15d` | `r15w` | `r15b` |

The live feature manifest uses `registers.r8` to mean the 16 low-byte names `al`, `cl`, `dl`, `bl`, `spl`, `bpl`, `sil`, `dil`, `r8b`–`r15b`; the architectural register named `r8` belongs to the `r64` class. High-byte registers `ah`, `bh`, `ch`, `dh` are not implemented and are not recognized register aliases. When used as undeclared operands they follow ordinary symbol resolution and produce `E_UNDEFINED_SYMBOL`; they must not be inferred as supported from x86 knowledge. `spl`, `bpl`, `sil` and `dil` require a REX prefix; `r8b`–`r15b` use REX.B as applicable. The feature manifest exposes `register_model.low_byte_alias_policy`; it explicitly marks the forced-REX aliases, the REX.B extension range and high-byte register exclusion.

The compiler's internal register-name table ranges were introduced in schema v16 and are retained in the live schema v39: r64 codes `0..15`, r8 codes `16..31`, r32 codes `32..47`, and r16 codes `48..63`. Operand IR kinds 1, 2, 5 and 6 identify r64, r8, r32 and r16 register nodes respectively. These are compiler/agent interface details; source programs use the names in the table above.

Memory operands use a **64-bit effective address**. A base/index operand has a 64-bit base register, an optional 64-bit index register, optional scale and optional signed 32-bit displacement. The absolute operand `[disp32]` has no base or index register; its signed 32-bit value is sign-extended to the 64-bit effective address. The data width comes from the register operand in supported `mov` and `lea` forms; a 16-bit or 32-bit data operand does not make the address a 16-bit or 32-bit address.

```asm
[rbx]
[rbx+16]
[rbp-8]
[rsp+32]
[rbx+rcx]
[rbx+rcx*4]
[rbx+rcx*4+16]
[rdi+rsi*8-8]
[r13+r9*8]
[0xB8000]
[0xB8000+16]
[-1]
mov eax,[r13+r9*8-16]
mov [r12+r15*2],r14d
lea r9w,[rbp]
mov rax,[0xB8000]
```

The effective address is `base + index * scale + displacement` for base/index operands and simply the sign-extended `displacement` for an absolute operand. Omitted index and displacement contribute zero, and an omitted scale is one. Scale is restricted to 1, 2, 4 or 8. The base and index must be 64-bit general-purpose registers. `rsp` is not permitted as an index register because the x86 SIB index encoding reserves that register value; `r12` is valid as an extended index. The displacement is signed 32-bit and is rejected rather than truncated when out of range. Segment overrides, address-size overrides, base-less indexed addressing (an absolute displacement combined with an index or scale) and symbolic RIP-relative addressing are not implemented.

## 6. Implemented instruction forms

The following table is the currently supported instruction subset; it is not a statement that every x86-64 form for these mnemonics exists.

| Mnemonic | Implemented operand forms |
|---|---|
| `nop`, `syscall` | no operands |
| `ret` | no operand (`C3`) or one `imm16` (`C2 iw`) |
| `in` | `al/ax/eax,imm8` or `al/ax/eax,dx` |
| `out` | `imm8,al/ax/eax` or `dx,al/ax/eax` |
| `mov` | `r64,r64`; `r8,r8`; `r64,imm`; `r8,imm8`; `r16,r16`; `r16,imm16`; `r32,r32`; `r32,imm32`; `r64/r32/r16,[base+index*(scale)+disp]`; `[base+index*(scale)+disp],r64/r32/r16`; the same register/memory pairs with an absolute `[disp32]` address; the previously implemented `r8` immediate and memory forms |
| `add`, `adc`, `sbb`, `sub`, `and`, `or`, `xor`, `cmp` | `r64,r64`; `r64,imm` (signed imm8/imm32); `r8,r8`; `r8,imm8`; `r32,r32`; `r32,imm32`; `r16,r16`; `r16,imm16` |
| `test` | `r64,r64`; `r64,imm32`; `r8,r8`; `r8,imm8`; `r32,r32`; `r32,imm32`; `r16,r16`; `r16,imm16` |
| `lea` | `r64`, `r32` or `r16` destination with `[base+disp]`, `[base+index*(scale)+disp]` or absolute `[disp32]` |
| `xchg` | matching-width `r64,r64`; `r32,r32`; `r16,r16` |
| `push` | `r16`; `r64`; qword memory (`[mem64]`); signed `imm8`; signed `imm32` |
| `pop` | `r16`; `r64`; qword memory (`[mem64]`) |
| `inc`, `dec`, `not`, `neg` | `r64` |
| `mul`, `imul`, `div`, `idiv` | one operand: `r8` or `r64`; implicit accumulator/data registers |
| `shl`, `shr`, `sar` | `r64,imm8`; `r64,cl`; `r8,imm8`; `r8,cl` |
| `rol`, `ror`, `rcl`, `rcr` | `r64,imm8`; `r64,cl`; `r8,imm8`; `r8,cl` |
| `bswap` | `r64` |
| `movzx`, `movsx` | `r64,r8` |
| `jmp`, `je`, `jne`, `jz`, `jnz` | one label target; automatic signed rel8/rel32 |
| `call` | one label target; signed rel32 |

`in` and `out` implement the 12 base port-I/O forms. The data operand is restricted to AL, AX or EAX; the port operand is either DX or an immediate expression in the unsigned range `0..255`. AX forms use operand-size prefix `66`; EAX forms use the default 32-bit operand size. Encodings are `E4/E5 ib` and `EC/ED` for IN, and `E6/E7 ib` and `EE/EF` for OUT. RAX, other registers, memory operands and out-of-range immediate ports are rejected. Port I/O may fault at runtime when the processor privilege state disallows it; RUASM does not attempt to prove CPL/IOPL permissions.

`je` and `jz` are encoding aliases. `jne` and `jnz` are encoding aliases. Branch instructions take a label name, not a general expression. There are no explicit `short` or `near` qualifiers.

Every implemented instruction family that accepts a base/index memory operand in the sections below also accepts the absolute `[disp32]` operand in the same operand position and width: MOV, the ALU/TEST memory forms, LEA, MOVZX/MOVSX, BT/BTS/BTR/BTC memory/register forms, SETcc and CMOVcc. The absolute form is a memory operand, not an immediate; Section 34 defines its syntax, range and encoding.

In the indexed forms, `index` is optional, `(scale)` is optional and defaults to 1 when omitted, and `disp` is an optional signed 32-bit displacement. `base` and `index` are 64-bit registers; `rsp` is invalid as `index`. `r64`, `r32`, `r16` and `r8` names above refer exactly to the register sets in Section 5. MOV, LEA and XCHG reject mixed-width register operands. The newly added 16/32-bit register classes do not imply that every instruction family supports those widths. `imm`, `imm8`, `imm32` refer to an evaluated integer that fits the selected encoding; the compiler rejects unsupported ranges or operand combinations rather than silently truncating them in the implemented forms. For `mov r8,imm8`, the accepted value range is unsigned `0..255` or signed `-128..-1`; the latter is emitted as its low-byte two's-complement bit pattern. Values `-129` and `256` are rejected with `E_RANGE` rather than truncated.

A `mov r64,imm` immediate is first checked against the signed 32-bit range `-2147483648..2147483647`. Values in that range emit the seven-byte sign-extended form (`REX.W`, `C7`, `register/memory` `C0+rd`, `imm32`). Values from `2147483648` through `0xFFFFFFFF` and any unsigned 64-bit value up to `0xFFFFFFFFFFFFFFFF` emit the ten-byte movabs form (`REX.W`, `B8+rd`, eight little-endian immediate bytes); values outside the unsigned 64-bit range are rejected with `E_RANGE`. The same range rules apply to negative values below `-2147483648`, which are representable as unsigned 64-bit and therefore encode as movabs, never wrapped. `r16` and `r32` destinations keep their existing ranges (`0..65535`/signed `imm16`; `0..4294967295` for `r32`). Exact bytes are pinned by `tests/64-bit-immediate-r64-v1.asm` and `tests/64-bit-immediate-r64-v1.expected.bin` (125 bytes from the GNU `as --64` oracle); overflow and destination-width violations are negative atomically.

## 7. Branch layout

`jmp`, `je`, `jne`, `jz` and `jnz` begin with near-size layout and may shrink to signed rel8 when the final displacement is in `-128..127`. Otherwise they use signed rel32. `call` always uses signed rel32.

Branch relaxation uses a monotonic fixed-point process. When an instruction width changes because a label-dependent expression changes, layout is repeated. If active short branches participate in a layout oscillation for 64 resolving scans, the compiler conservatively freezes those short branches as near and continues. Final emission also demotes any short branch that no longer fits and restarts layout. This fallback prioritizes valid output and convergence over minimum size in pathological cases. The general stabilization limit is 2048 iterations.

`--time` reports `Layout passes` and `Short branches` in addition to elapsed time and output size.

## 8. Determinism and diagnostics

For the same compiler binary, source bytes and command-line arguments, output bytes are deterministic. Layout decisions do not depend on wall-clock time. `--time` affects reporting, not instruction selection.

Source errors use stable codes: `E_SYNTAX` (malformed or unsupported construct), `E_RANGE` (integer literal or shift range), `E_IDENTIFIER` (invalid/reserved symbol name), `E_DUPLICATE_SYMBOL`, `E_UNDEFINED_SYMBOL`, `E_SYMBOL_LIMIT` (more than 2048 symbols) and `E_OUTPUT_LIMIT` (more than 4194304 output bytes). Input failures use `E_INPUT`; output I/O failures use `E_OUTPUT`. JSON diagnostics are written to `stderr`. For source diagnostics, line numbers are 1-based and columns are 1-based byte columns. A compiler-level input error without a source location uses `line: 0` and `column: null`; an unavailable location may also be `null`, and output I/O errors may omit location fields. The diagnostic contract does not yet return expected-token sets, operand candidates or byte-level fix suggestions.

The compiler validates source before publishing the output. A failed compilation must not be treated as having produced a usable output; current tests verify that a previous output file remains unchanged after a source error.

## 9. Explicit non-goals inherited from language version 0.2

The following are not implemented: sections; complete 8/16/32/64-bit coverage across all instruction families; memory-immediate ALU/TEST forms; all x86-64 instructions; x87/MMX/SSE/AVX/AVX-512; REP-prefixed string sequences; macros; conditional assembly; structures; namespaces/local labels; string and character data; alignment/reservation/origin directives; file inclusion; relocatable objects; relocations; linker; procedure declarations; ABI annotations; debug information; standard library or runtime.

The long-term project may add these features, but they must be specified and tested before being advertised through `--features=json`. For the exact partial width scope and excluded forms in the current `register_model.unimplemented_width_families` and `instructions` fields.



## 10. Unary register operations

RUASM 1.9.0 implements `inc`, `dec`, `not` and `neg` for register operands at 8, 16, 32 and 64 bits. For 8-bit operations, all 16 low-byte aliases in `registers.r8` are accepted: `al`, `cl`, `dl`, `bl`, `spl`, `bpl`, `sil`, `dil` and `r8b`–`r15b`. Sixteen-, 32- and 64-bit forms use the corresponding register classes listed in `--features=json`. The assembler emits the operand-size and REX prefixes required by x86-64. These unary instructions accept register operands only; memory, immediate and multiple-operand variants are not part of this release. Exact encodings are checked by `tests/unary-register-widths-v1.asm` and its expected binary.

## 11. ISA record model

The compiler has one shared eight-byte dispatch/ISA record table in `core/ruasm-core.asm`. Each record contains a 16-bit `name_offset` (low byte in byte 0, high byte in byte 6), `handler_id`, `form_id`, `descriptor_length` and two descriptor bytes. A zero name offset terminates the table. The operand-contract and encoding-strategy IDs are derived from `form_id` through two eight-byte tables, so the record remains eight bytes wide. For typed-data records, `descriptor_length` remains the element width in bytes; instruction records use it as the number of valid descriptor bytes.

The record is consumed by mnemonic dispatch and by the feature serializer. ISA model v4 publishes the exact eight-byte layout and the two numeric ID dictionaries. The IDs classify the current accepted operand contract and encoding strategy; they do not imply that every operation is generated from metadata. Handler IDs remain active.

`form_id=1` describes fixed-opcode instructions with zero operands. `form_id=2` describes a single `r16` or `r64` register operand encoded as opcode base plus the register low three bits; r16 adds operand-size prefix `66`, and extended registers use REX.B. PUSH and POP use this form for r16/r64 register operands; PUSH immediate remains specialized and accepts only signed imm8/imm32. NOP encodes as `90`, RET as `C3` for the no-operand form, and SYSCALL as `0F 05`; PUSH r64 uses base `50`, and POP r64 uses base `58`.

RUASM 1.12.0 appends 30 zero-operand fixed-opcode records to the same registry: `clc` `F8`, `stc` `F9`, `cmc` `F5`, `cld` `FC`, `std` `FD`, `cli` `FA`, `sti` `FB`, `hlt` `F4`, `int3` `CC`, `int1` `F1`, `leave` `C9`, `retf` `CB`, `pushfq` `9C`, `popfq` `9D`, `sahf` `9E`, `lahf` `9F`, `cdqe` `48 98`, `cqo` `48 99`, `cpuid` `0F A2`, `rdtsc` `0F 31`, `rdmsr` `0F 32`, `wrmsr` `0F 30`, `rdpmc` `0F 33`, `ud2` `0F 0B`, `emms` `0F 77`, `sysenter` `0F 34`, `sysexit` `0F 35`, `clts` `0F 06`, `invd` `0F 08` and `wbinvd` `0F 09`. Each accepts no operands and rejects any operand, comma or memory form with `E_SYNTAX`. Each spelling is additionally reserved as a label identifier (`E_IDENTIFIER`), consistent with the label path's symbol-name validation. An `EQU` declaration of a fixed-opcode spelling is rejected because the token classifies as the fixed instruction; the appended declarative records are appended after the pre-existing declarative forms so established form indices remain stable, and the registry is addressed by an 8-bit index (256 slots). `tests/fixed-opcodes-v1.asm` and its expected binary pin all 58 no-explicit-operand instructions to 85 exact bytes. This fixture includes the 30 additional fixed-opcode ISA records, the original NOP/RET/SYSCALL forms, and the implicit-operand/string/conversion forms.

`form_id=5` describes label-target branches. JMP uses descriptor `e9eb` and consumes both near and short opcodes from the table; conditional branches retain their near/short descriptor pairs and automatic relaxation. CALL uses `form_id=7`, descriptor `e8`, and remains rel32-only. `form_id=6` describes the existing Group-3 opcode-extension records for MUL/IMUL/DIV/IDIV. `form_id=0` remains the explicit transitional boundary for specialized handlers; data directives also use form zero and are identified by their data handler and element-width descriptor. No instruction should be treated as fully declarative merely because its mnemonic appears in `mnemonics`.


## 12. Shift and rotate forms

`SHL`, `SHR`, `SAR`, `ROL`, `ROR`, `RCL` and `RCR` accept only register destinations in the current implementation. The destination is either one of the implemented 64-bit general-purpose registers (`r64`) or any of the 16 low-byte registers in `registers.r8`. The count operand is either an immediate from 0 through 255 (`imm8`) or exactly `cl`. No memory destination, 16-bit destination or 32-bit destination is implemented.

For count one, the encoder selects the compact `D0`/`D1` opcode family. Other immediate counts use `C0`/`C1` followed by an immediate byte. CL-count forms use `D2`/`D3`. The ModR/M opcode-extension field selects the operation. The processor applies its architecturally defined count masking.

The live feature manifest lists all 12 shift forms under `instructions.shift` and all 16 rotate forms under `instructions.rotate`. Agents must use that inventory rather than infer support from the mnemonic list.


## 13. Byte-order and byte-extension operations

`BSWAP` accepts exactly one `r32` or `r64` general-purpose register. It reverses the byte order of the selected destination width: four bytes for `r32`, eight bytes for `r64`. The 8-bit and 16-bit forms, memory operands and extra operands are invalid. For `r32`, the architectural write to the 32-bit register also clears the upper 32 bits of the corresponding 64-bit register.

`MOVZX` and `MOVSX` accept exactly two operands. The destination is an `r16`, `r32` or `r64` register; the source is either one of the 16 implemented low-byte registers or a memory operand whose source width is implicitly one byte. `MOVZX` zero-extends that byte to the destination width; `MOVSX` sign-extends it. The source width is not inferred from a larger register: only `r8` or byte memory is accepted. Immediate sources, `r64`/`r32`/`r16` register sources, 8-bit destinations, memory destinations, high-byte registers `ah/ch/dh/bh` and additional operands are invalid. A memory source uses the ordinary address grammar (`[base+index*scale+disp]`) and the shared SIB/displacement encoder; no explicit `byte` size keyword is part of RUASM syntax.

The live schema v39 feature arrays `instructions.byte_order` and `instructions.extend`, plus the `instructions.extend_source` object, publish the exact widths, source forms, implicit byte width and opcode pairs. `register_model.implemented_instruction_widths` also lists the newly supported width classes. Presence in `mnemonics` alone never authorizes an unlisted form.


### Encoding contract for byte-order and byte-extension forms

| Form | Encoding | Width behavior |
|---|---|---|
| `BSWAP r32` | `0F C8+rd`; `REX.B` for `r8d`–`r15d` | Four-byte reversal; no `REX.W` |
| `BSWAP r64` | `REX.W 0F C8+rd`; `REX.B` for `r8`–`r15` | Eight-byte reversal |
| `MOVZX r16,r/m8` | `66 0F B6 /r` | Zero-extend 8 → 16 |
| `MOVZX r32,r/m8` | `0F B6 /r` | Zero-extend 8 → 32; architectural r32 write clears upper r64 half |
| `MOVZX r64,r/m8` | `REX.W 0F B6 /r` | Zero-extend 8 → 64 |
| `MOVSX r16,r/m8` | `66 0F BE /r` | Sign-extend 8 → 16 |
| `MOVSX r32,r/m8` | `0F BE /r` | Sign-extend 8 → 32; architectural r32 write clears upper r64 half |
| `MOVSX r64,r/m8` | `REX.W 0F BE /r` | Sign-extend 8 → 64 |

For register sources, `r/m8` is one of the 16 entries in `registers.r8`. `spl`, `bpl`, `sil` and `dil` require a bare REX prefix when no other REX bit is needed; `r8b`–`r15b` set REX.B. For memory sources, the destination width supplies the operand-size prefix/REX.W while the instruction opcode fixes the source width at one byte. Address base/index extensions continue to use REX.B/REX.X from the shared memory encoder. The compiler emits no unnecessary REX prefix: exact-byte tests pin the canonical minimal form.

## 14. Group-3 multiply and divide instructions

The following single-register forms are implemented. The operand must be exactly one general-purpose register of the declared width. The accepted register names are the complete 16-entry register classes `r8`, `r16`, `r32` and `r64` published in `registers`.

| Mnemonic | Operand width | Encoding | Group-3 extension |
|---|---|---|---:|
| `MUL` | `r8` | `F6 /4` | 4 |
| `MUL` | `r16` | `66 F7 /4` | 4 |
| `MUL` | `r32` | `F7 /4` | 4 |
| `MUL` | `r64` | `REX.W F7 /4` | 4 |
| `IMUL` | `r8` | `F6 /5` | 5 |
| `IMUL` | `r16` | `66 F7 /5` | 5 |
| `IMUL` | `r32` | `F7 /5` | 5 |
| `IMUL` | `r64` | `REX.W F7 /5` | 5 |
| `DIV` | `r8` | `F6 /6` | 6 |
| `DIV` | `r16` | `66 F7 /6` | 6 |
| `DIV` | `r32` | `F7 /6` | 6 |
| `DIV` | `r64` | `REX.W F7 /6` | 6 |
| `IDIV` | `r8` | `F6 /7` | 7 |
| `IDIV` | `r16` | `66 F7 /7` | 7 |
| `IDIV` | `r32` | `F7 /7` | 7 |
| `IDIV` | `r64` | `REX.W F7 /7` | 7 |

For `r16`, the operand-size override prefix `66` precedes any required REX prefix. `r32` uses the default 32-bit operand size; `r64` uses REX.W. Register indices 8–15 set REX.B at every supported width. Low-byte registers `spl`, `bpl`, `sil` and `dil` force a bare REX prefix; high-byte aliases `ah`, `bh`, `ch` and `dh` remain unsupported. Memory operands and immediate operands are not accepted by the one-operand Group-3 forms; the two-operand `IMUL` form is specified in section 36, and the three-operand immediate form remains unimplemented. The complete 16-form one-operand inventory is published by `instructions.multiply_divide` in feature schema v39.
`MUL` and one-operand `IMUL` use the implicit accumulator and produce a double-width result. `DIV` and `IDIV` use the architectural implicit double-width dividend and write quotient/remainder to the architecture-defined registers. Runtime divide-by-zero and quotient-overflow conditions remain processor exceptions; the assembler does not perform static divisor analysis.


## 15. Symbol and EQU resolution (Beta1)

Labels and `equ` constants share a single symbol table and remain subject to the same uniqueness and identifier rules. The compiler builds a dependency graph only for `equ` declarations. A directed edge from declaration A to declaration B means that A's expression references B as another `equ` symbol. References to ordinary labels are not graph edges because label values depend on output layout.

The graph resolver uses Kahn topological sorting. An `equ` declaration is ready when all referenced `equ` declarations have already been placed in the resolution order. Among multiple ready declarations, the compiler chooses the lowest symbol-table index. This deterministic tie-break makes the internal evaluation order reproducible. The language does not expose or require that order: a valid acyclic program must produce the same result regardless of the order in which independent `equ` declarations are written.

If the topological sort cannot place every `equ` declaration, the remaining graph contains a directed cycle. The compiler follows unresolved dependency edges to identify an actual cycle member and reports `E_EQU_CYCLE` at that declaration's source line. A declaration that merely depends on a cycle is not reported as the cycle member. An unknown symbol that is not an `equ` or label remains `E_UNDEFINED_SYMBOL`.

After graph-based `equ` resolution, the normal fixed-point layout remains authoritative for label addresses, expressions that depend on label offsets, instruction widths, and branch relaxation. The graph does not replace layout iteration and does not make the current flat-binary compiler a linker. The symbol limit is 2048. The graph metadata and tie-break were introduced in `--features=json` schema v16 and remain part of the live schema v39 contract.

`--time` reports layout passes. The graph's topological order is deterministic, but the reported layout-pass count remains a separate implementation metric; it is not the definition of expression semantics.


## 16. Compiler intermediate representation (Beta5 implementation contract)

Statement IR v4 stores one packed 8-byte record per physical source line: a 20-bit source byte offset, an 8-bit statement kind and an 8-bit ISA table index. Each statement has two associated 8-byte typed-operand slots (2097150 maximum). Register operands retain cached class/index values. Beta5 introduced the internal Expression AST v1 representation without changing source syntax. Beta7 subsequently extends the accepted instruction forms described in Section 17.

Memory operand nodes retain their source token length and line-relative source offset, and additionally cache the base register, optional index register, scale and index-presence flag. Their displacement is represented by an Expression AST v1 range when present. Immediate operand nodes retain their original source span and refer to an Expression AST v1 range. The original source remains available for stable operand-level diagnostics.

### Expression AST v1

Each node is 16 bytes. Node identifiers are 1-based. A node header uses byte 0 for kind, byte 1 for operator code, byte 2 for symbol-name length, and bytes 3..7 as reserved. The 8-byte payload is interpreted by kind:

| Kind | Payload | Meaning |
|---:|---|---|
| 1 | `u64` | Integer literal bit pattern |
| 2 | pointer | Name copied into the immutable expression-name pool |
| 3 | two `u32` values | Left child ID in low half; right child ID in high half |
| 4 | `u64` | Child node ID for unary negation |

Binary operator codes are 1=`+`, 2=`-`, 3=`<<`, 4=`>>`, 5=`&`, 6=`|`. Nodes are emitted in postorder, so the evaluator can process a contiguous per-operand node range using a bounded value stack. The operand metadata is an 8-byte value: low `u32` is the first node ID and high `u32` is the root node ID; both IDs are 1-based and the range is inclusive. Zero denotes no cached AST.

AST v1 is used for instruction immediate expressions, memory displacement expressions, `EQU`, and `DB`/`DW`/`DD`/`DQ` data expressions. The tree is constructed on first encounter and reused on later visits; symbol values are looked up again so forward labels and layout-dependent values are recalculated. The existing symbol table and EQU dependency graph remain authoritative.

The first Beta5 AST does not include an individual source span in every expression node. Source mapping remains at statement and operand level; node-precise diagnostic spans are a future IR refinement, not a current guarantee.

`EQU`, `DB`, `DW`, `DD` and `DQ` now use the same Expression AST v1 builder/evaluator as instruction immediates and memory displacements. Their syntax and evaluation rules are unchanged. The AST implementation is an internal execution representation and does not change the language grammar, arithmetic semantics, output bytes or diagnostic codes. The live `--features=json` schema v39 is authoritative for the exact capacities and field names; the initial AST metadata was introduced in schema v16. See `docs/BETA5-EXPRESSION-AST-V1.md`, `docs/BETA11-UNIFIED-EXPRESSION-AST-V1.md` and `agent/AGENT-CONTRACT-0.29.md`.


## 17. ALU and TEST GPR Widths (Beta7; memory forms added in revision 0.21)

Beta7 extended the existing arithmetic/logical group and `TEST` to matching-width `r16` and `r32` register operands. At that milestone, the new r16/r32 forms accepted register-register and register-immediate operands only. Engineering slice 1 (this specification revision) subsequently adds memory-source and memory-destination forms for the listed ALU/TEST families at all four widths; see Section 25.

The r16/r32 ALU register-register forms are:

- `ADD`, `ADC`, `SBB`, `SUB`
- `AND`, `OR`, `XOR`, `CMP`

Each accepts exactly two registers of the same width. The first operand is the destination; the second is the source. A mixed-width pair is `E_SYNTAX`. No implicit truncation, extension or register conversion is performed.

The matching register-immediate forms accept an integer expression whose value fits the selected width as an unsigned bit pattern or a representable negative signed value. Values outside the selected width produce `E_RANGE`; an existing output file remains unchanged. The encoder selects the sign-extended `83 /digit ib` form when the immediate bit pattern is representable by sign-extending one byte; otherwise it uses `81 /digit iw/id`. This optimization must not change the operation's bit pattern. The compact byte form is valid only when sign-extending the low byte reproduces the entire immediate bit pattern; a low byte below `0x80` cannot represent a value whose selected-width upper bits are all one.

`TEST` accepts matching-width r16/r32 register-register operands and full-width immediate operands. Immediate `TEST` uses the `F7 /0` form with a 16- or 32-bit immediate; it does not use the ALU `83` compact form.

For 16-bit operands the encoder emits operand-size prefix `66`. For 32-bit operands in 64-bit mode it omits `66` and `REX.W`. Extended register indices use REX.R/REX.B. Effective-address registers remain r64 and are outside this Beta7 ALU/TEST form set.

The live feature manifest schema v39 retains the existing `instructions.alu` and `instructions.test` arrays for register/register and register/immediate forms. The additional memory operand cross-products are defined by `instructions.alu_memory` and `instructions.test_memory`. Agents must use both the arrays and matrix objects as the accepted-form list; the presence of a mnemonic in `mnemonics` is not evidence that any unlisted operand form is supported.


## 18. ISA encoding metadata (Beta8, retained)

The shared ISA metadata for ALU and TEST now describes register-register, immediate, and the selected register-memory operand forms. `--features=json` schema v39 exposes the eight-byte table descriptors under `isa_model.declarative_forms`. The ALU descriptor contains the opcode base and ModR/M group extension used by register and memory forms; the TEST descriptor contains its register/memory opcode and immediate opcode. These are descriptive metadata pairs, not contiguous emitted bytes. See `docs/BETA8-DECLARATIVE-ALU-METADATA-V1.md` for the exact layout. Operand acceptance and the remaining encoding stages are still implemented by the common handlers.


## 19. Conditional branches (Beta9)

The compiler accepts the following label-only conditional branches: `JO`, `JNO`, `JB`, `JAE`, `JE`, `JNE`, `JBE`, `JA`, `JS`, `JNS`, `JP`, `JNP`, `JL`, `JGE`, `JLE` and `JG`. `JZ` and `JNZ` are aliases for `JE` and `JNE`, respectively. Their conditions are the architectural x86-64 condition predicates over OF, CF, ZF, SF and PF; the CPU evaluates them at runtime.

| Branch | Condition |
|---|---|
| `JO` / `JNO` | OF = 1 / OF = 0 |
| `JB` / `JAE` | CF = 1 / CF = 0 |
| `JE` / `JNE` (`JZ` / `JNZ`) | ZF = 1 / ZF = 0 |
| `JBE` / `JA` | CF = 1 or ZF = 1 / CF = 0 and ZF = 0 |
| `JS` / `JNS` | SF = 1 / SF = 0 |
| `JP` / `JNP` | PF = 1 / PF = 0 |
| `JL` / `JGE` | SF != OF / SF = OF |
| `JLE` / `JG` | ZF = 1 or SF != OF / ZF = 0 and SF = OF |

All Jcc operands must resolve to labels. The layout engine selects signed rel8 when it fits after fixed-point layout and otherwise uses signed rel32. `CALL` remains rel32. The exact list is exposed through `instructions.branches`; the relaxed set is exposed through `instructions.branch_relaxation.relaxed_mnemonics`. The eight-byte declarative ISA table publishes each Jcc near/short opcode pair using form id 5 and `descriptor_kind = jcc_relaxation`.


## 20. Beta10: Group-3 opcode metadata (retained)

Beta10 did not change source syntax or accepted operands. It changed the eight-byte ISA record classification for `MUL`, `IMUL`, `DIV` and `IDIV` from a non-published legacy form to declarative form id 6. The descriptor length is two bytes and the descriptor pair is respectively `f604`, `f605`, `f606` and `f607`. The live `--features=json` schema v39 publishes these entries with `operand_form: "gpr_single"` and `descriptor_kind: "group3_opcode_extension"`.

The descriptor explains the existing handler's table inputs: F6 is the byte-operation opcode base and `/4` through `/7` are the Group-3 ModR/M operation extensions. For r8 operands it emits F6; for r16/r32/r64 operands it emits F7 with the corresponding operand-size and REX prefixes. This does not add memory operands, immediate operands, or IMUL's two-/three-operand forms. The specialized handler still validates and encodes the complete accepted form. Beta12 retains the same descriptors unchanged.


## 21. Unified expression evaluation (Beta11)

All seven expression-bearing contexts use the same Expression AST v1 representation and evaluator: instruction immediates, memory displacements, `EQU`, `DB`, `DW`, `DD` and `DQ`. This changes the internal evaluation path, not the source grammar or accepted operator set.

For `EQU` and typed data directives, the compiler caches each parsed expression tree by its absolute byte offset in the original source buffer. The cache stores AST range metadata, not numeric results. Symbol references are resolved again whenever the expression is evaluated, including later symbol-resolution and layout passes. Therefore a forward label used through `EQU` must reflect the final converged layout rather than the first address seen.

The live `intermediate_representation.expression_ast.scope` array and `generic_expression_cache` object in feature schema v39 define the machine-readable coverage and cache layout. `legacy_expression_paths` is empty. The cache does not add syntax, change the operator precedence rules, or provide per-node source spans.
Parentheses may nest. The AST builder keeps a separate operand-stack base for each recursive expression frame, so an inner expression cannot consume a pending operand from the surrounding expression. `tests/unified-expression-nested-v1.asm` is the exact-byte regression for the form `0x1000+(win_entry-section_start)` and deeper grouped operations.


## 22. Nested expression frames

Parenthesized expressions are parsed recursively. Each nested expression owns an independent AST-builder operand-stack base. On completion it must leave exactly one root node, which becomes one operand in its parent expression. A nested parser frame must not inspect, consume, or count operands belonging to an enclosing frame. The same rule applies regardless of nesting depth within the implementation limit.


## 23. Declarative ISA Engine v1 (Beta12)

Beta12 revises the shared ISA record to eight bytes without changing existing accepted syntax or machine-code output. The record keeps the mnemonic-name offset, handler ID, operand-form ID, descriptor length and two descriptor bytes; RUASM 1.12.0 widens the name offset to 16 bits (low byte at byte 0, high byte at byte 6) and derives the operand-contract and encoding-strategy IDs from the form byte through two eight-byte tables. `isa_model.schema_version` is 4, and `record_bytes` is 8. The live feature schema v39 publishes the identifier dictionaries and the per-form IDs.

JMP now has declarative form 5 with descriptor bytes `e9eb`: E9 is the near opcode and EB is the short opcode. Its handler reads both bytes from the shared registry while retaining the existing monotonic rel8/rel32 relaxation algorithm. CALL has declarative form 7 and descriptor `e8`; it reads its opcode from the table but remains rel32-only. The Jcc forms retain their established near/short opcode pairs and branch relaxation.

The registry now declares operand contracts and encoding strategies by numeric IDs. These IDs are machine-readable classifications, not claims that every instruction is generated solely from the metadata. Handler IDs remain part of dispatch. Most operand validators and encoder paths remain specialized; form zero is the explicit transitional boundary. This release is therefore a partial declarative ISA engine, not complete table-driven x86-64 encoding and not FASM parity.


## 24. Beta12: Declarative ISA Engine v1

Beta12 publishes ISA model v4 in feature schema v39. Each shared registry record is eight bytes: the six established fields followed by the operand-contract and encoding-strategy identifiers. The current dictionaries and per-form values are authoritative in `--features=json` and schema `agent/schemas/ruasm-features-v39.schema.json`. The declarative migration is partial: the handler ID and specialized validation/encoding paths remain part of the implementation.


## 25. ALU/TEST: register and memory operands

Редакция 0.21 добавляет формы с одним операндом памяти для `ADD`, `ADC`, `SBB`, `SUB`, `AND`, `OR`, `XOR`, `CMP` и `TEST`. Поддерживаются ширины 8, 16, 32 и 64 бита и оба порядка операндов: `op reg, [mem]` и `op [mem], reg`.

Ширина памяти однозначно выводится из единственного GPR-операнда. Например, `add word` не требуется и не допускается: `add [rax+8], bx` задаёт 16-битную операцию, а `add [rax+8], ebx` — 32-битную. Базовый и индексный адресные регистры по-прежнему 64-битные.

Недопустимы memory-to-memory, immediate-to-memory, memory-to-immediate и смешанные ширины. Для ALU кодировщик выбирает opcode направления `r/m,reg` или `reg,r/m`; для TEST используются `84 /r` в r8 и `85 /r` в r16/r32/r64. TEST не изменяет операнды и устанавливает флаги по результату AND.

В feature schema v39 прежние массивы `instructions.alu` и `instructions.test` сохраняют 64 и 8 конкретных register/register и register/immediate форм. Новые матрицы `instructions.alu_memory` и `instructions.test_memory` задают соответственно 64 и 8 форм через декартово произведение мнемоник, ширин и порядка операндов. `memory.operand_width_policy` равен `inferred-from-register`.


## 26. Выбор длины смещения памяти

Для допустимого memory operand компилятор выбирает кратчайший архитектурно разрешённый вариант: без смещения, когда он допустим; signed `disp8` для диапазона от -128 до +127; signed `disp32` для остальных значений. Для баз RBP/R13 кодируется обязательное нулевое смещение, когда этого требует форма ModR/M. Выбор длины не меняет эффективный адрес и семантику команды. Границы закреплены тестом `tests/memory-displacement-boundaries-v1.asm`.

Это локальная оптимизация кодирования и не означает полного паритета с FASM. Семейства инструкций и отдельные функции самого ассемблера учтены в `docs/X86-ISA-COVERAGE-BASELINE.md`.


## 27. SETcc — conditional byte result (introduced in RUASM 1.10.0)

RUASM implements all 16 architectural SETcc conditions. Each instruction accepts exactly one destination: one of the 16 implemented low-byte GPR registers (`al`, `cl`, `dl`, `bl`, `spl`, `bpl`, `sil`, `dil`, `r8b`–`r15b`) or one memory operand. The memory destination is exactly one byte; no explicit size qualifier is part of the source grammar. Immediate operands, 16/32/64-bit registers, multiple operands and the legacy high-byte registers `ah`, `ch`, `dh`, `bh` are rejected.

The compiler emits `0F 90+cc /0`. The condition nibble `cc` follows the architectural order: `o=0`, `no=1`, `b=2`, `ae=3`, `e=4`, `ne=5`, `be=6`, `a=7`, `s=8`, `ns=9`, `p=10`, `np=11`, `l=12`, `ge=13`, `le=14`, `g=15`. `setz` is an alias for `sete`; `setnz` is an alias for `setne`. No other spelling aliases are promised in this language version.

At execution time, SETcc reads the status flags and writes the integer value 1 or 0 to its destination. It does not modify EFLAGS. The predicates are: `o=OF`; `no=not OF`; `b=CF`; `ae=not CF`; `e=ZF`; `ne=not ZF`; `be=CF or ZF`; `a=not CF and not ZF`; `s=SF`; `ns=not SF`; `p=PF`; `np=not PF`; `l=SF != OF`; `ge=SF == OF`; `le=ZF or SF != OF`; `g=not ZF and SF == OF`. The assembler encodes the predicate; only the processor evaluates runtime flags.

The live feature manifest publishes this contract as `instructions.setcc`, including the canonical 16-element condition order, the two aliases, `operand_form = r8_or_memory`, byte width 1 and opcode description. The mnemonic inventory includes the 16 canonical condition spellings and the two aliases. `tests/setcc-v1.asm` and its exact-byte oracle cover each condition, the 16 low-byte register encodings, alias spellings, memory, REX and indexed SIB addressing.

## 28. Compact ALU feature matrix (schema v27; retained in v37)

The v26 feature contract represents the register/register and register/immediate forms of `ADD`, `ADC`, `SBB`, `SUB`, `AND`, `OR`, `XOR` and `CMP` as a compact matrix under `instructions.alu`: 8 mnemonics × 4 widths × 2 operand forms. The compiler's accepted forms are unchanged. This replaces a repetitive 64-string list with three finite dimensions; agents must take the Cartesian product and must not infer any additional forms from x86 familiarity. Memory forms remain separately described by `instructions.alu_memory` and `instructions.test_memory`.


### CMOVcc condition-controlled move

RUASM 1.10.0 accepts all 16 CMOVcc condition suffixes and aliases `cmovz`/`cmovnz`. The destination is a 16-, 32- or 64-bit GPR. The source is either a GPR of exactly the same width or a memory operand whose width is inferred from the destination. Immediate, byte-register, memory-destination and mismatched-width forms are invalid. Encoding uses `0F 40+cc /r`; `66` is used for 16-bit operands and REX.W for 64-bit operands. CMOVcc preserves flags.


## 29. Implementation note - Statement IR v4 (RUASM 1.12.0)

The internal statement cache uses packed 64-bit records: source offset in bits 0..19, statement kind in bits 20..27 and ISA table index in bits 28..35. This internal representation does not change accepted source syntax or emitted machine-code bytes. The source limit is 1048575 bytes, so the source offset fits 20 bits; the 8-bit index addresses the full 256-slot declarative registry. Operand-form and encoding metadata remain in the shared eight-byte ISA record and are not duplicated in each statement record.


## 30. RUASM 1.12.7 — exact stack-operand contract (retained in 1.12.10)

This section supersedes the RUASM 1.12.0 stack-register width description above. The live manifest is schema v39; the stack contract retains the qword memory forms introduced in 1.12.7.

| Instruction form | Accepted operands | Notes |
|---|---|---|
| `PUSH r16` | `ax`, `cx`, `dx`, `bx`, `sp`, `bp`, `si`, `di`, `r8w`–`r15w` | Emits operand-size prefix `66`, opcode `50+rd`, and `REX.B` for r8w–r15w. |
| `PUSH r64` | `rax`–`rdi`, `r8`–`r15` | Emits opcode `50+rd`; extended registers use `REX.B`. |
| `PUSH [mem64]` | Any accepted memory operand: `[base+index*(scale)+disp32]` or absolute `[disp32]` | Emits opcode `FF /6` with the memory ModR/M and SIB bytes; extended base/index registers set `REX.B`/`REX.X`/`REX.R`. |
| `PUSH imm8` | Signed range -128..127 | Emits `6A ib`; the processor sign-extends the immediate for 64-bit stack operation. |
| `PUSH imm32` | Signed range -2147483648..2147483647, when not representable by the selected imm8 form | Emits `68 id`; the processor sign-extends the immediate in 64-bit mode. |
| `POP r16` | The 16 registers listed for `PUSH r16` | Emits `66`, opcode `58+rd`, and `REX.B` for extended registers. |
| `POP r64` | The 16 registers listed for `PUSH r64` | Emits opcode `58+rd`; extended registers use `REX.B`. |
| `POP [mem64]` | The same memory operand classes as `PUSH [mem64]` | Emits opcode `8F /0` with the memory ModR/M and SIB bytes. |

`PUSH r32` and `POP r32` are not valid operand-size forms in 64-bit mode and return `E_SYNTAX`. Size-qualified memory operands (for example `qword [rax]`), immediate operands to `POP`, and any additional operands are also rejected; the stack memory width is fixed at 64 bits. The compiler does not silently widen a 32-bit register to 64 bits. `PUSH r16`/`POP r16` use a 16-bit stack transfer and update RSP by two bytes; the default r64 and memory forms transfer eight bytes. The exact r16 fixture contains all 16 r16 registers in both directions (80 bytes): `tests/isa-stack-r16.asm`. The exact stack-memory fixture is `tests/stack-memory-v1.asm` (136 bytes), covering base, extended base, RSP/RBP special cases, disp8/disp32 boundaries, index and scale, extended index and absolute `[disp32]`; Linux and Windows test runners compare the complete output byte-for-byte.

The current canonical grammar is `spec/grammar-0.29.ebnf`. `PUSH` and `POP` are separate grammar productions rather than members of the generic unary-instruction family. This prevents a grammar consumer from assuming arbitrary `operand` forms are accepted.

## 31. Implicit-operand zero-operand instructions

`instructions.no_operand` contains 58 tokens. “Zero operand” means the source line has no explicit operands; it does not mean the instruction has no architectural inputs or outputs. The exact architectural effects are specified in `spec/SEMANTICS-0.33.md`. The string mnemonics use implicit RSI/RDI/AL/AX/EAX/RAX state as appropriate and process exactly one element per instruction. No `REP`, `REPE` or `REPNE` prefix form is implemented.


## 32. RUASM 1.12.3 — RET imm16

`RET` is no longer a pure zero-operand instruction. It has exactly two accepted source forms:

| Instruction form | Accepted operands | Encoding |
|---|---|---|
| `RET` | none | `C3` |
| `RET imm16` | one immediate expression that evaluates to `0..65535` | `C2` followed by the immediate in little-endian order (`C2 iw`) |

The immediate is unsigned and is emitted without sign extension or truncation. `ret -1` and `ret 65536` are rejected with `E_RANGE`. `ret rax`, a label operand (`ret label` or `ret label+1`), and a second operand are rejected with `E_SYNTAX`. An undefined symbol in the immediate expression is rejected with `E_UNDEFINED_SYMBOL`, like any other unresolved expression. An `equ` constant is an ordinary immediate expression and is accepted when its value is in range.

The live manifest publishes the accepted form as the `instructions.branches` entry `RET imm16` and as the `instructions.ret_immediate` object with `operand_form` `imm16`, `range` `[0, 65535]`, `encoding_hex` `c2 iw`, `byte_order` `little-endian` and `signed` `false`. The exact bytes are pinned by `tests/ret-imm16.asm` and `tests/ret-imm16.expected.bin`, compared byte-for-byte by `test.sh` and `windows/test.ps1`. The remaining negative forms are covered by the WP-3 negative-contract run in both harnesses.


## 33. RUASM 1.12.3 — Group-3 register widths

RUASM 1.12.3 extends the one-operand MUL/IMUL/DIV/IDIV handler to r16 and r32 in addition to the pre-existing r8 and r64 forms. The compiler's Group-3 `/digit` descriptor and the implicit accumulator/data-register semantics are unchanged. Exact-byte fixture `tests/group3-widths-v1.asm` pins all four widths, REX.B cases and the low-byte forced-REX cases. Invalid operand classes remain rejected without replacing output.


## 34. RUASM 1.12.5 — absolute memory addressing (`[disp32]`)

RUASM 1.12.5 adds one memory-operand form: an absolute address written as a bracketed expression with no base register, for example `[0xB8000]`, `[0xB8000+16]`, `[target]` or `[-1]`. It is accepted wherever the same instruction family already accepts a base/index memory operand in the same operand position and width. It is not a new immediate form and does not relax any width or operand-order rule.

| Property | Contract |
|---|---|
| Syntax | `[expression]`, where the expression contains no base register |
| Accepted families | MOV, ADD/ADC/SBB/SUB/AND/OR/XOR/CMP, TEST, LEA, MOVZX/MOVSX, BT/BTS/BTR/BTC (memory/register), SETcc, CMOVcc — in their existing memory operand positions and widths |
| Address value | Signed 32-bit displacement, sign-extended by the processor to the 64-bit effective address |
| Accepted displacement range | `-2147483648..2147483647` |
| Encoding | ModR/M `mod=00`, `r/m=100`; SIB `scale=00`, `index=100` (none), `base=101`; then four displacement bytes, least-significant first |
| Prefixes | `66` for r16 before any REX byte; REX.W for r64; REX.R when the register operand is r8–r15/r8b–r15b; a bare REX for `spl`/`bpl`/`sil`/`dil`; two-byte `0F` opcodes retain their prefix |
| Relaxation | None: the displacement always occupies four bytes, including for `[0]` and small values |

The displacement expression uses the ordinary expression grammar and may reference labels and `EQU` constants. Forward labels are resolved during layout exactly like other displacement expressions. The feature manifest publishes this form as `memory.absolute_disp32`.

A value outside the signed 32-bit range is rejected with `E_RANGE` and must not replace an existing output file. This includes positive literals such as `0x80000000` and `0xFFFFFFFF`, which are not silently reinterpreted as negative displacements. An absolute address combined with an index or scale, such as `[0xB8000+rax*4]`, is not part of this form; use an explicit base register instead. Missing brackets, an empty bracket pair and other malformed forms are rejected with `E_SYNTAX`.

The exact bytes are pinned by `tests/absolute-memory-v1.asm` and `tests/absolute-memory-v1.expected.bin` (291 bytes), whose reference output was produced with GNU `as --64` and `objcopy`. The fixture covers r8/r16/r32/r64 loads and stores, extended and low-byte registers, ALU/TEST, LEA, MOVZX/MOVSX, BT, SETcc and CMOVcc. Linux and Windows harnesses compare the complete output byte-for-byte and check out-of-range, base-less-index and malformed forms for atomic rejection.

## 35. RUASM 1.12.8 — indirect JMP/CALL (`r64`, `[mem64]`)

RUASM 1.12.8 adds near indirect control transfers for `JMP` and `CALL`. The accepted forms are exactly:

| Form | Encoding | Notes |
|---|---|---|
| `JMP r64` | `FF /4` | ModR/M `11 100 rrr`; `REX.B` for `r8`–`r15`. |
| `CALL r64` | `FF /2` | ModR/M `11 010 rrr`; `REX.B` for `r8`–`r15`. |
| `JMP [mem64]` | `FF /4` | Fixed qword memory operand using the shared addressing model. |
| `CALL [mem64]` | `FF /2` | Fixed qword memory operand using the shared addressing model. |

The memory operand accepts the same `base+index*scale+disp32` and absolute `[disp32]` forms as the other memory families. The width is fixed at 64 bits; there is no size qualifier. The indirect forms are fixed-size and are not part of the rel8/rel32 branch-relaxation algorithm. `JMP label` and `CALL label` remain the direct forms listed in `instructions.branches`.

`CALL` pushes the address of the following instruction and decrements RSP by eight; `JMP` does not touch the stack. Neither instruction modifies the status flags. The memory form loads the 64-bit target address from the effective address before transferring control.

The following operand classes are rejected with `E_SYNTAX` and must not replace an existing output file: `r32`, `r16`, `r8`, far and segment forms, size-qualified memory operands, extra operands and malformed brackets. A displacement outside the signed 32-bit range is rejected with `E_RANGE`.

The feature manifest publishes this scope as `instructions.indirect_branches` in schema v39. The exact bytes are pinned by `tests/indirect-branch-v1.asm` and `tests/indirect-branch-v1.expected.bin` (234 bytes, 70 forms). The reference output was produced independently with GNU `as --64` and `objcopy`; the fixture covers all 16 r64 registers in both directions, base and extended-base memory operands, RSP/RBP special cases, disp8/disp32 boundaries, index and scale, extended index and absolute `[disp32]`. Linux and Windows harnesses compare the complete output byte-for-byte and check the negative forms for atomic rejection.

## 36. RUASM 1.12.9 — two-operand IMUL (`r16/r32/r64, r/m`)

RUASM 1.12.9 adds the x86-64 two-operand signed multiply. The accepted forms are exactly:

| Form | Encoding | Notes |
|---|---|---|
| `IMUL r16, r16` | `66 0F AF /r` | Register source must match the 16-bit destination. |
| `IMUL r16, [mem]` | `66 0F AF /r` | Memory source is read as a word (16 bits). |
| `IMUL r32, r32` | `0F AF /r` | Register source must match the 32-bit destination. |
| `IMUL r32, [mem]` | `0F AF /r` | Memory source is read as a dword (32 bits). |
| `IMUL r64, r64` | `REX.W 0F AF /r` | Register source must match the 64-bit destination. |
| `IMUL r64, [mem]` | `REX.W 0F AF /r` | Memory source is read as a qword (64 bits). |

The destination register selects the operand width; the second operand has no independent width. A register source must have exactly the destination width, and a memory source is read at the destination width. The memory operand uses the shared `base+index*scale+disp32` and absolute `[disp32]` addressing model; no size qualifier is accepted.

`IMUL dst, src` computes the signed product of the destination and source and stores the low half of the product in the destination; the carry and overflow flags indicate whether the full product fits. This is distinct from one-operand `IMUL`, which multiplies the implicit accumulator and writes a double-width result to the architecture-defined register pair.

`r8` operands, mismatched register widths, a memory destination, an immediate source and a third operand are rejected with `E_SYNTAX`; an out-of-range memory displacement is rejected with `E_RANGE`. A failed form must not publish or replace output. The one-operand `MUL`/`IMUL`/`DIV`/`IDIV` encodings and bytes are unchanged.

The feature manifest publishes this scope as `instructions.imul_operands` in schema v39. The exact bytes are pinned by `tests/imul-operands-v1.asm` and `tests/imul-operands-v1.expected.bin` (191 bytes, 34 forms). The reference output was produced independently with GNU `as --64` and `objcopy`; the fixture covers all three widths, extended registers, base and extended-base memory operands, RSP/RBP special cases, disp8/disp32 boundaries, index and scale, and absolute `[disp32]`. Linux and Windows harnesses compare the complete output byte-for-byte and check the negative forms for atomic rejection.

## 37. RUASM 1.12.10 — three-operand IMUL with immediate source

RUASM 1.12.10 adds the standard three-operand signed multiply forms. The accepted grammar is exactly `IMUL destination, source, immediate`; the destination is r16/r32/r64, the register source (when used) must have the same width, and memory source width is inferred from the destination. The third operand must be an immediate expression. Examples: `imul rax, rbx, 7`, `imul eax, [rsi+8], -12`, `imul ax, cx, 128`.

| Destination width | Source | Short encoding | Full encoding | Immediate constraint |
|---|---|---|---|---|
| r16 | same-width register or memory | `66 6B /r ib` | `66 69 /r iw` | signed imm8 when sign-extension preserves the 16-bit value; otherwise 16-bit immediate bit pattern |
| r32 | same-width register or memory | `6B /r ib` | `69 /r id` | signed imm8 when possible; otherwise 32-bit immediate bit pattern |
| r64 | same-width register or memory | `REX.W 6B /r ib` | `REX.W 69 /r id` | signed imm8 when possible; otherwise signed imm32, sign-extended by the processor |

The encoder prefers `6B /r ib` whenever the immediate is representable as a sign-extended 8-bit value at the destination width. Otherwise it uses `69 /r iw` for r16 or `69 /r id` for r32/r64. For r64, the full immediate must fit signed 32-bit range. For r16/r32, the expression must fit the corresponding unsigned-width or signed-negative bit-pattern range accepted by the existing GPR immediate policy. The emitted immediate is little-endian.

The two-operand `IMUL destination, source` remains a separate `0F AF /r` form and is unchanged. The non-standard two-operand immediate spelling `imul rax, 5` is rejected; do not infer an omitted source register. r8, mismatched register widths, memory destination, non-immediate third operand, fourth operand and out-of-range immediate are rejected with `E_SYNTAX` or `E_RANGE`, without replacing prior output.

The live feature manifest publishes this separately as `instructions.imul_immediate`. Exact bytes are pinned by `tests/imul-immediate-v1.asm` / `tests/imul-immediate-v1.expected.bin` (82 bytes, 15 forms); RUASM, FASM 1.73.35 and GNU `as --64`/`objcopy` independently produce identical output. Linux and Windows test harnesses compare the complete golden binary and check atomic rejection of invalid forms.
