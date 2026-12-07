# RUASM — AI-agent vibecoding guide

This document is the authoritative companion for ИИ-агентов, which write RUASM 1.12.10
source by hand or generate it programmatically. The whole point of RUASM is that an agent
can emit a few dozen exact bytes deterministically, with a small, stable grammar and
machine-checkable error semantics, instead of discovering the language by trial and error.

The single source of truth for accepted forms is the live manifest: `ruasm --features=json`
(feature schema v39; current document contract v0.40). This guide is kept in sync with it by `tests/wp3-negative-contract.txt`
and the WP-3 block in `windows/test.ps1` / `test.sh`. Anything the manifest does not
advertise must be rejected loudly (E_SYNTAX/E_INPUT/E_IDENTIFIER/E_RANGE/E_UNDEFINED_SYMBOL/
E_EQU_CYCLE), never silently turned into bytes.

## 1. Core invariants (read these first)

1. **Case sensitive, ASCII.** Tokens are byte-exact: `jz` and `je` are the same single
   encoded condition but two distinct spellings; both are reserved (see §6).
2. **One statement per physical line.** No statement continuation, no multi-line macros.
   Total source ≤ 1,048,575 bytes; one line ≤ 4,095 bytes; one token ≤ 65 bytes.
3. **Four data directives, one EQU form.**
   `db expr[,expr...]` / `dw` / `dd` / `dq` with decimal or `0x`-hex literals;
   unary `+`/`-`, binary `+ - << >> & |`, parentheses. `label:`, `name equ expr`.
   Integer math is unsigned 64-bit, wrapping. Shift counts 0..63 (E_RANGE otherwise).
4. **64-bit flat binary output**, ≤ 4,194,304 bytes. ELF64 on Linux hosts, PE32+ on
   Windows hosts. No `org`, `align`, sections, includes, macros, listing/map, relocations,
   object files, linker. Text/JSON diagnostics only. Those absences are *contract*, they
   are not "missing features to improvise".
5. **Determinism.** EQU dependency graph = Kahn topological sort, dependencies-first, ties
   broken by lowest symbol-table index; EQU cycles are `E_EQU_CYCLE` (code 7). Branch
   relaxation is a monotonic fixed point with signed-8-bit short / signed-32-bit near
   displacements; 2048 max iterations. Identical input ⇒ identical bytes (byte-exact
   fixtures prove it; see `tests/*.expected.bin`).

## 2. What an agent should emit (minimum tokens, maximum predictability)

Prefer exactly these forms; they are the ones with exact-byte fixtures and declarative
ISA descriptors (`ruasm --features=json` publishes the authoritative list; `isa_model`,
`instructions`, `mnemonics`, `no_operand` are machine-readable and grep-asserted in
`tools/contract-audit.sh`):

- `nop`, `ret` (`C3`) or `ret imm16` (`C2 iw`), `syscall` (0F 05) and the fixed-opcode zero-operand records: `clc` `F8`,
  `stc` `F9`, `cmc` `F5`, `cld` `FC`, `std` `FD`, `cli` `FA`, `sti` `FB`, `hlt` `F4`,
  `int3` `CC`, `int1` `F1`, `leave` `C9`, `retf` `CB`, `pushfq` `9C`, `popfq` `9D`,
  `sahf` `9E`, `lahf` `9F`, `cdqe` `48 98`, `cqo` `48 99`, `cpuid` `0F A2`,
  `rdtsc` `0F 31`, `rdmsr` `0F 32`, `wrmsr` `0F 30`, `rdpmc` `0F 33`, `ud2` `0F 0B`,
  `emms` `0F 77`, `sysenter` `0F 34`, `sysexit` `0F 35`, `clts` `0F 06`, `invd` `0F 08`,
  `wbinvd` `0F 09`.
- `mov`/`lea`/`xchg` r64/r32/r16 families and byte forms; `add`/`sub`/`xor`/`cmp`/... ALU
  register-register and register-immediate; `test` forms; `push`/`pop` r16/r64, plus `push` signed imm8/imm32;
  `jmp label` / `call label` / 16 `jcc` + `jz`/`jnz` aliases (automatic rel8/rel32);
- `bswap` r32/r64, `movzx`/`movsx` r16/r32/r64 from r8 or implicit byte memory;
  `bt`/`bts`/`btr`/`btc` r16/r32/r64 reg-reg, reg-imm8, inferred-width memory-register;
  `setcc`/`cmovcc` (16 conditions + aliases, exact 36 spellings reserved);
- `shl`/`shr`/`sar`/`rol`/`ror`/`rcl`/`rcr` r64/r8 with imm8 or cl (no cl-forms of
  higher widths — rejected);
- `inc`/`dec`/`not`/`neg` register forms, all widths;
- two-operand `imul r16/r32/r64, r/m16/r/m32/r/m64` (`0F AF /r`): the destination register
  selects the width, a register source must match it, and a memory source is read at that width.

**Do not emit**: high-byte `AH/CH/DH/BH` (REX conflict, rejected), `LOCK`, memory-immediate
bit operations, far control transfer (`jmp far`, `call far`), `loop`/`jcxz`/`jrcxz`,
x87/MMX/SSE, ALU/TEST `mem,imm`,
two-operand immediate-source `imul` (`imul rax,5`),
32-bit base/index in addressing (`mov rax,[r13d]`), and any extra token on a zero-operand
fixed-opcode form (`nop rax`, `hlt 1`, `clc rax`, ...). These are *unsupported by contract*
and must fail loudly with an E_* diagnostic, never be improvised into bytes. The enumerated,
machine-checked list lives in `tests/wp3-negative-contract.txt` and is asserted by the WP-3
block of `test.sh` / `windows/test.ps1`.

Near indirect control transfer is supported in 1.12.8 exactly as `jmp r64`, `jmp [mem64]`
(`FF /4`), `call r64` and `call [mem64]` (`FF /2`). The width is fixed at 64 bits; r32/r16/r8,
far/segment and size-qualified memory forms are rejected. Read `instructions.indirect_branches`.

Two distinct multi-operand `imul` forms are supported. The two-operand form is exactly
`imul r16/r32/r64, r/m16/r/m32/r/m64` (`0F AF /r`): the destination selects the width; a
register source must match it and memory width is inferred. The three-operand immediate form
is exactly `imul destination, source, immediate` (`6B /r ib` or `69 /r iw|id`), with destination
r16/r32/r64, same-width register or inferred-width memory source, and an immediate third
operand. The compiler prefers sign-extended imm8; an r64 full immediate must fit signed imm32.
Do not use the non-standard shorthand `imul rax, 5`; the two-operand immediate-source form is
rejected. r8, mixed widths, memory destination, non-immediate third operand and extra operands
are rejected. One-operand Group-3 forms are unchanged. Read `instructions.imul_operands` and
`instructions.imul_immediate` separately.

`ret` has exactly two accepted forms: no operand (`C3`) and one unsigned `imm16`
(`C2 iw`, little-endian, range `0..65535`). `ret -1` and `ret 65536` are `E_RANGE`;
`ret rax`, a label operand and a second operand are `E_SYNTAX`. The exact bytes are
pinned by `tests/ret-imm16.asm`.

For RUASM 1.12.10, PUSH/POP register forms are exactly r16 and r64; r32 forms such as
`push eax`, `pop eax`, `push r8d` and `pop r8d` are rejected with `E_SYNTAX`. Memory forms
are a separate, explicitly advertised qword contract: `push [mem64]` and `pop [mem64]`.
Do not infer widths from generic x86 knowledge. Select XCHG forms from the live
`instructions.exchange` matrix.

## 3. Diagnostics are stable and machine-parseable

`--check --diagnostics=json` reports one JSON object per failure with stable codes:
`E_INPUT` (1), `E_SYNTAX` (2), `E_RANGE` (3), `E_EQU_CYCLE` (7), `E_IDENTIFIER`/reserved,
byte-exact `E_INPUT` rejection at 1,048,576 bytes. Misplaced labels, duplicate symbols and
64-byte identifiers are rejected with source positions. Previous output is never replaced
on a failed compile (atomicity — asserted by `test.sh`).

## 4. Reserved identifiers (spellings matter)

The 36 exact SETcc/CMOVcc spellings and the 30 fixed-opcode spellings are reserved as
*label* identifiers (`E_IDENTIFIER`). Declaring `clc equ 1` is rejected with `E_SYNTAX`
because the token classifies as the fixed instruction before the EQU parser. Do not write
code that relies on mnemonic names as identifiers.

## 5. Token budget notes (why this language is cheap for agents)

- No preprocessor, includes, macros, sections, directives beyond DB/DW/DD/DQ/EQU: an
  agent's emit loop is "text line → bytes", no frontend state to track.
- `mnemonics` + `no_operand` + `declarative_forms` are published machine-readably:
  an agent can validate its own output plan against `--features=json` without compiling.
  The WP-3 negative contract (`tests/wp3-negative-contract.txt`) is the machine-checked
  complement: every form the manifest does *not* advertise is rejected and emits no bytes.
- Case sensitivity is a token-cost feature: no alias resolution heuristics; exact
  spellings only (pure matching, no silent rewrites).
- Branch labels relax; an agent can write short labels and get correct short/near bytes.
- Token budget: the canonical agent example (`agent/examples/minimal.asm`) stays within an
  8-token budget (a `mov rax,42` + `ret` program is 3 tokens); the WP-3 test enforces it.
  One statement per line, one token ≤ 65 bytes — keep the emit loop "text line → bytes".

## 6. Exactness workflow for agents

1. Pick the form from `--features=json` (never from memory of "x86").
2. Emit one statement per line, ≤65-byte tokens, ≤4095-byte line.
3. `--check` (and `--check --diagnostics=json` on failure) before trusting bytes.
4. Compare exact bytes against `tests/<fixture>.expected.bin` for any new instruction form
   you add to the suite; negative forms must keep prior output files intact.
5. Re-run `tools/contract-audit.sh` after any grammar/literal change; `test.sh` after any
   source change; `sha256sum -c SHA256SUMS` after any manifest-relevant file change.

## 7. Implicit-operand string instructions and stack-width rules

RUASM 1.12.10 publishes 58 entries in `instructions.no_operand`. The string-family entries (`MOVSB/MOVSW/MOVSD/MOVSQ`, `CMPS*`, `SCAS*`, `STOS*`, `LODS*`) take no explicit source operands but operate through RSI/RDI and the accumulator as documented in `spec/SEMANTICS-0.35.md`. Each instruction processes exactly one element. `REP`, `REPE` and `REPNE` are not supported. The spelling `MOVSD` denotes the string move-dword instruction in this subset; SSE scalar `MOVSD` is not implemented.

Stack operations are not generic unary forms. `PUSH` accepts r16/r64, qword `[mem64]` (`FF /6`) and signed imm8/imm32. `POP` accepts r16/r64 and qword `[mem64]` (`8F /0`); `POP` has no immediate form. The memory width is fixed at 64 bits, so size-qualified memory forms are rejected; r32 forms are also rejected. The 16-bit register forms use prefix `66`; extended r16 registers also require `REX.B`. Consult `instructions.stack` and `instructions.stack_memory` before emitting either operation.

Current normative sources: `spec/grammar-0.29.ebnf`, `spec/RUASM-LANGUAGE-SPEC-0.39.md`, `spec/SEMANTICS-0.35.md`, `agent/AGENT-CONTRACT-0.40.md`. The live payload is schema v39.
