> RUASM identity transition: this contract applies to the RUASM 1.11.5 repair snapshot. ROOT SEED 1.0.8 reproduces its paired historical source/binary and builds legacy Stage0; current compiler convergence starts from the pinned RUASM 1.11.5 transition seed. The immutable RUASM 1.11.4 predecessor rejects the current source with E_INPUT and is not the current compiler builder.

# RUASM Agent Contract 0.30

**Applies to:** RUASM 1.11.5  
**Interface:** native command line, feature JSON, diagnostic JSON, Statement IR v4, typed operand IR v1, Expression AST v1, GPR Widths v1, ALU/TEST GPR Widths v1, SETcc/CMOVcc, BSWAP and MOVZX/MOVSX  
**Compatibility:** fail closed on an unknown schema or an unadvertised operand form.

## ALU/TEST memory forms (schema v30)

The compiler accepts register/memory and memory/register forms for `ADD`, `ADC`, `SBB`, `SUB`, `AND`, `OR`, `XOR`, `CMP`, and `TEST` at widths 8, 16, 32, and 64 bits. Exactly one operand is memory and the other is a same-width GPR. The register determines memory width (`memory.operand_width_policy = inferred-from-register`); no explicit memory-size qualifier is accepted.

Memory-to-memory, immediate-to-memory, memory-to-immediate, and mixed-width register/memory forms are rejected. The encoding uses the architectural x86 opcode direction bit: ALU destination-memory uses `r/m,reg`; destination-register uses `reg,r/m`. TEST is logically symmetric and emits the `84` byte opcode for r8 or `85` for r16/r32/r64. The address grammar and the existing memory operand IR are unchanged.

In schema v29, `instructions.alu` is a compact object with `mnemonics`, `widths` and `operand_forms`; its Cartesian product defines exactly 64 register/register and register/immediate combinations. `instructions.test` remains the exact 8-entry array. New memory forms are represented by compact cross-product objects `instructions.alu_memory` and `instructions.test_memory`: operation mnemonic(s), width classes and operand orders. This advertises 64 additional ALU forms and 8 additional TEST forms without duplicating every string. The feature manifest is an exact accepted-form contract, not a claim that the complete x86 ISA or FASM feature set is implemented.

## SETcc and compact ALU matrix (schema v30)

`instructions.alu` is no longer a 64-element string array. Read its three dimensions and enumerate only their Cartesian product: eight operation names, four widths and two operand forms (`register,register`, `register,immediate`). Do not infer memory combinations from this matrix; those are in `alu_memory`/`test_memory`.

`instructions.setcc` publishes all 16 condition suffixes in architectural opcode order and the alias mapping `z -> e`, `nz -> ne`. Each of the 18 accepted mnemonic spellings takes exactly one destination of form `r8_or_memory`; memory width is one byte. The encoding is `0F 90+cc /0`. The exact destination class is one of the 16 names in `registers.r8` or a memory operand accepted by the existing address grammar. High-byte registers (`ah`, `ch`, `dh`, `bh`), wider registers, immediates and multiple operands are invalid.

SETcc reads CPU status flags and writes `1` or `0`; it does not alter flags. Use it only when the preceding instruction is known to establish the intended flags. The CPU, not the compiler, evaluates the predicate at runtime. The suffix predicates match the corresponding Jcc conditions. `setz` is an alias for `sete`; `setnz` is an alias for `setne`.

The compact matrix and SETcc metadata are intentionally structured so an agent can validate operand classes before emitting source. Treat schema v24’s `instructions.alu` array as an older contract; never apply v26 object access to v24 data.

## 1. Discover the compiler contract

Run these commands before generating source:

```sh
./ruasm --version=json
./ruasm --features=json
```

`--version=json` uses schema 1. `--features=json` uses schema 30. Verify compiler version, host, target, output format, source and statement limits, symbol limits, directives, registers, register width model, instruction forms, branch policy and the `intermediate_representation` object, including typed operand and Expression AST metadata.

## 2. Statement IR v4

The compiler constructs one packed 8-byte record per physical source line. This is an internal implementation contract, not user-authored syntax:

| Bit range | Field | Meaning |
|---|---|---|
| 0..19 | `source_offset_u20` | Byte offset from the beginning of the source; the 1048575-byte source limit fits |
| 20..27 | `kind_u8` | Statement classification |
| 28..35 | `isa_index_u8` | Index in the ISA table (256-slot registry) |

Kinds are `0` blank/comment, `1` label, `2` EQU, `3` data, `4` instruction and `255` unknown. The ISA table is the single source of operand-form and encoding metadata; IR stores the index and does not duplicate these bytes. Unknown lines are not silently accepted: the normal parser remains responsible for their diagnostic. The main source pass uses the cached ISA index rather than searching the mnemonic table again.

**Typed operand IR v1 is intentionally partial.** It caches r64/r8/r32/r16 registers, including all 16 low-byte names in the r8 class, decomposes memory base/index/scale, and builds Expression AST v1 for instruction immediates and memory displacements. The AST is an internal compiler representation; agents still write the documented source grammar and should not generate IR records.

## 3. Emit canonical source

- Use one statement per physical line.
- Source syntax is case-sensitive. Emit lowercase mnemonics, `db`, `dw`, `dd`, `dq`, `equ` and register names.
- Use ASCII identifiers. Labels are written alone as `name:`; trailing instructions on the same line are invalid.
- Use only operand forms advertised by the live feature manifest.
- For conditional branches, use a label target and one of the 16 `jcc` mnemonics or aliases `jz`/`jnz`; `call` is rel32-only and is not covered by conditional-branch relaxation. Read `instructions.branches` and `instructions.branch_relaxation` rather than infer support from x86 mnemonic familiarity.
- `DB`, `DW`, `DD` and `DQ` accept comma-separated expressions and emit 1, 2, 4 or 8 little-endian bytes per value. Out-of-range values return `E_RANGE`; values are never silently truncated.

## 4. Resolve symbols deterministically

`EQU`-to-`EQU` dependencies are resolved with Kahn topological sorting. Labels are excluded from that graph because their values depend on layout. The ordering and tie-break policy are part of the live `symbols.dependency_graph` feature contract. Cycles return `E_EQU_CYCLE`; unknown names return `E_UNDEFINED_SYMBOL`. The graph does not replace fixed-point layout or branch relaxation.

## 5. Validate before publishing output

```sh
./ruasm program.asm --check --diagnostics=json
./ruasm program.asm -o program.bin --quiet
```

Read the exit status and parse diagnostics from stderr. A failed compilation must not replace a prior output file. `--time` reports process elapsed time, layout passes and short-branch count; it is not a pure inner-loop throughput measurement.

## 6. Versioned machine-readable documents

| Command | Schema | Purpose |
|---|---:|---|
| `--version=json` | 1 | Compiler identity, host, target and output format |
| `--features=json` | 30 | Language limits, Statement IR v4, typed operand IR v1, Expression AST v1, GPR width model, operand forms, graph policy and ISA metadata |
| `--diagnostics=json` | 1 | Stable diagnostic code, message and optional source location |

The Linux feature snapshot is `tests/expected.features.json`; Windows reports `windows-x86_64`. The running compiler is authoritative.

## 7. Implemented boundary and omissions

Only forms in the live feature manifest are implemented. The eight-byte ISA table drives a limited set of fixed, register and selected register-memory forms; SETcc and CMOVcc remain specialized handlers and do not acquire a declarative descriptor merely because they are listed. The ISA is still a limited x86-64 integer subset. RUASM 1.11.5 is not FASM-equivalent and does not provide the full x86-64 ISA, relocatable objects, relocations, a linker, macros/modules, procedure/ABI declarations, debugger or OS SDK. Never infer a missing feature from a mnemonic family or from the long-term roadmap.

## 8. Minimal agent workflow

```text
read --version=json and --features=json
        |
        v
verify schema, target, limits, IR contract and exact operand forms
        |
        v
write source using canonical grammar
        |
        v
run --check --diagnostics=json
        |
        +---- error ---> parse stable code + line ---> make minimal fix
        |
        v
compile to a fresh output path
        |
        v
check exit status, output size and (when required) exact bytes/hash
```


## 9. Typed Operand and Expression AST IR (Beta5)

Every physical source statement has two 8-byte operand slots. Register kinds 1 and 2 cache r64/r8 class and index. Kind 3 is a memory operand source span with cached base register, optional index register, scale and index flag. Kind 4 is an immediate-expression source span. The memory-node layout and operand-node fields were introduced in schema v16 and are retained in the live schema v30 contract.

Expression AST v1 uses 16-byte nodes, at most 1048576 nodes per compilation. It supports the existing expression operators only: unary `+`/`-`, binary `+`, `-`, `<<`, `>>`, `&`, `|`, parentheses, decimal/hex literals and symbols. Node kinds, operator codes, payload layout and operand metadata were introduced in `intermediate_representation.expression_ast` in schema v16 and are retained in the live schema v30 contract. The live AST scope is `instruction_immediate`, `memory_displacement`, `EQU`, `DB`, `DW`, `DD` and `DQ`. `legacy_expression_paths` is empty.

The compiler builds an AST on the first encounter and re-evaluates it on later layout passes. Symbol values are looked up again each time; agents must not treat a forward-label value as constant merely because its syntax tree is cached. Each nested parser frame has an independent operand-stack base and returns exactly one expression root to its parent. The public lexical limits are `source.max_line_bytes = 4095` and `source.max_token_bytes = 65`. Since an EQU/data expression is one token, parentheses count toward the 65-byte token limit: a simple expression containing 32 nested parenthesis pairs is accepted, while 33 pairs exceed the token limit and return `E_SYNTAX`. The internal AST frame table has 4096 slots as a defensive capacity; this is not the user-visible nesting limit. The generic cache is indexed by absolute source-byte offset; its 8-byte entries use a four-byte address stride. Distinct expression starts are at least two source bytes apart (comma-separated operands or separate statements), so cache entries do not overlap. Per-node source spans and a public IR dump command are not implemented; source diagnostics remain at statement/operand granularity.

## 10. GPR Widths v1 (Beta6)

The compiler recognizes 16 names in each GPR width class. `registers.r8` is the low-byte register set `al`, `cl`, `dl`, `bl`, `spl`, `bpl`, `sil`, `dil` and `r8b` through `r15b`; the 64-bit register named `r8` belongs to `r64`. The `r8` class is a width class, not the spelling of the architectural register R8. Use `register_model` and the live `instructions` object to determine which operations accept each width.

Beta6 implements these new width families only:

- `mov`: matching-width register/register for r8/r16/r32/r64; immediate-to-register and memory load/store remain limited to the forms in the live feature manifest.
- `lea`: r16/r32/r64 destination with a 64-bit base/index memory expression.
- `xchg`: matching-width register/register for r16/r32/r64.

Memory base/index registers are still r64. Mixed register widths are rejected; the assembler never inserts implicit conversions. MOV r16/r32 immediates are range checked and produce `E_RANGE` when they cannot be represented by the selected encoding. Beta7 introduced register-register and register-immediate forms. Engineering slice 1 extends ALU/TEST with matching-width register-memory and memory-register forms for r8/r16/r32/r64; see section 11 and `docs/ALU-MEMORY-OPERANDS-V1.md`. Stack, shift/rotate and multiply/divide remain width-limited; BSWAP and MOVZX/MOVSX are now explicitly represented by their exact width/source contracts in v27.

`tests/gpr-widths-v1.asm` plus `tests/gpr-widths-v1.expected.bin` are the canonical exact-byte fixture. Use the live feature JSON rather than infer support from a mnemonic or register name.


## 11. ALU and TEST GPR Widths (Beta7 + engineering slice 1)

The live feature contract is schema v30. `instructions.alu` compactly defines 64 exact register/register and register/immediate combinations; `instructions.test` retains 8. The new `instructions.alu_memory` object defines the cross-product of eight ALU mnemonics, four widths and two operand orders (64 forms). `instructions.test_memory` defines TEST at the same four widths and two operand orders (8 forms). `memory.operand_width_policy` is `inferred-from-register`. Treat the matrix objects and remaining arrays together as the complete accepted-form inventory; do not infer additional forms from mnemonic or register-name recognition.

Rules for agent-generated source:

- Use matching-width register pairs only. For example, `add eax,ecx` is valid while `add eax,rbx` is invalid.
- For ALU/TEST, use either a register pair, a listed immediate form, or exactly one memory operand plus one same-width GPR. The GPR determines memory width. Memory-to-memory and immediate-to-memory are rejected.
- Keep immediates representable in the selected operand width. Out-of-range values return `E_RANGE` and preserve an existing output file.
- The assembler chooses compact sign-extended imm8 encodings for ALU operations when they preserve the exact selected-width bit pattern. This does not change source-level arithmetic semantics. TEST immediate forms remain full-width.
- Effective addresses continue to use r64 base and index registers.

Register/immediate fixture: `tests/alu-gpr-widths-v1.asm`. Memory fixture: `tests/alu-memory-operands-v1.asm` with `tests/alu-memory-operands-v1.expected.bin`. The Linux and Windows harnesses reject mixed widths, invalid memory combinations and out-of-range immediates atomically.



## 12. Unary GPR widths (RUASM 1.9.0)

`inc`, `dec`, `not` and `neg` accept exactly one register operand in each advertised width: `r8`, `r16`, `r32` or `r64`. The supported `r8` inventory is `al`, `cl`, `dl`, `bl`, `spl`, `bpl`, `sil`, `dil`, `r8b`–`r15b`; the 16/32/64-bit classes use the 16 architectural names exposed in `registers`. The encoder selects `FE/F6` for byte operands, `FF/F7` for wider operands, emits `66` for r16, REX.W for r64 and REX.B for extended registers. Memory operands, immediates and multiple operands are rejected. The canonical exact-byte fixture is `tests/unary-register-widths-v1.asm` and `tests/unary-register-widths-v1.expected.bin`.

This adds the complete 16-register low-byte GPR set to the already implemented byte-width forms; it does not add memory unary forms or new instruction families. `spl/bpl/sil/dil` always require a REX prefix, and `r8b`–`r15b` require the corresponding REX extension bit. High-byte registers `ah/ch/dh/bh` remain unsupported because their encodings are incompatible with a REX prefix. Consult the live `register_model` and `instructions` fields for exact forms.

## ISA model schema v3 (Beta8)

The `isa_model.declarative_forms` array now includes ALU and TEST descriptor records. Interpret them by `descriptor_kind`:

- `alu_group_extension`: `descriptor_hex` is `[register/register opcode, ModR/M /digit]`.
- `test_opcode_pair`: `descriptor_hex` is `[register/register opcode, immediate opcode]`.

These metadata describe the shared encoder; they are not machine-code bytes to append directly. A descriptor does not imply additional operand forms beyond those explicitly listed in `instructions` and `register_model.implemented_instruction_widths`. Prefix selection, operand validation, ModR/M construction and immediate selection remain handler-defined in this release.


## 13. Conditional branch contract (Beta9; retained in Beta12)

RUASM implements all 16 x86 condition-code branches with label operands: `jo`, `jno`, `jb`, `jae`, `je`, `jne`, `jbe`, `ja`, `js`, `jns`, `jp`, `jnp`, `jl`, `jge`, `jle` and `jg`. `jz` aliases `je`; `jnz` aliases `jne`. `jmp` is unconditional and `call` is not a conditional branch.

The live `instructions.branches` inventory is authoritative. `instructions.branch_relaxation.relaxed_mnemonics` enumerates the forms that can shrink from signed rel32 to signed rel8 during monotonic fixed-point layout. `call` remains signed rel32. `isa_model.declarative_forms` publishes each conditional branch descriptor as `{"operand_form":"label","descriptor_kind":"jcc_relaxation","descriptor_hex":"NNMM"}`: the first byte is the second byte of the near `0F 8x` opcode and the second byte is the short `7x` opcode. This is metadata, not emitted bytes; the encoder constructs the final displacement.

Condition evaluation is architectural x86 behavior: JO/JNO test OF; JB/JAE test CF; JE/JNE test ZF; JBE/JA test CF or ZF; JS/JNS test SF; JP/JNP test PF; JL/JGE compare SF with OF; JLE/JG combine ZF with SF/OF. RUASM assembles the branch and does not statically evaluate runtime flags.


## 14. Group-3 declarative descriptors (Beta10; retained in Beta12)

The live `isa_model.declarative_forms` array now publishes the four existing one-register Group-3 forms: `mul`, `imul`, `div` and `idiv`. Each record has `operand_form: "gpr_single"`, `descriptor_kind: "group3_opcode_extension"`, and a two-byte `descriptor_hex`: `f604` (MUL), `f605` (IMUL), `f606` (DIV), `f607` (IDIV). The first byte is the byte-register opcode base F6; the second byte is the ModR/M `/digit` extension. For an r64 source, the encoder selects REX.W and opcode F7; for byte registers it uses F6; SPL/BPL/SIL/DIL force a bare REX prefix, and R8B–R15B set REX.B. The descriptor is metadata, not a byte sequence to append verbatim.

This release does not expand accepted operand forms: each instruction still accepts exactly one r64 or low r8 register operand. Memory operands, immediate operands, 16/32-bit forms, and two-/three-operand IMUL remain unsupported. Operand parsing, register-class validation and final ModR/M construction remain in the specialized Group-3 handler. Schema v19 makes the handler's existing table inputs visible to agents; it does not claim a universal declarative encoder.


## 15. Unified Expression AST (Beta11)

All expression-bearing contexts use Expression AST v1. Beta11 routes them through the same builder and evaluator: instruction immediates, memory displacements, `EQU`, `DB`, `DW`, `DD` and `DQ`. The generic cache is indexed by the expression's absolute source-byte offset from the original source buffer. Each cache entry is 8 bytes, addressed at four times that offset, and stores the AST range metadata; distinct expression starts are at least two bytes apart, so entries do not overlap. The fixed capacity is 1048576 source positions, matching the 1048575-byte input limit plus the zero-based offset contract.

The first encounter builds an immutable postorder AST. Later visits—including repeated EQU graph evaluation and layout passes—reuse that AST and resolve symbol values against the current symbol table. Do not cache the numeric value of a symbol or assume that forward labels are stable before branch relaxation converges. The cache stores syntax structure, not evaluated results.

The language grammar and operator set are unchanged. Unary `+`/`-`, binary `+`, `-`, `<<`, `>>`, `&`, `|`, decimal and hexadecimal literals, symbols and parentheses share one parser/evaluator across all seven contexts. Existing exact-byte and failure-atomicity behavior is retained.


## 16. Declarative ISA Engine v1 (Beta12)

Beta12 widens the shared ISA registry record from 6 to 8 bytes. The layout is: `name_offset_low_u8`, `handler_id_u8`, `form_id_u8`, `descriptor_length_u8`, `descriptor_byte0_u8`, `descriptor_byte1_u8`, `name_offset_high_u8`, `reserved_u8`. RUASM 1.11.5 widens the mnemonic-name offset to 16 bits so the registry can grow past the 255-byte literal pool; the `operand_contract_id` and `encoding_strategy_id` are derived from `form_id` through two eight-byte tables (`isa_contract_by_form`, `isa_strategy_by_form`) and are published unchanged in `isa_model.operand_contracts` and `isa_model.encoding_strategies`.

RUASM 1.11.5 appends 30 fixed-opcode zero-operand records to the shared eight-byte ISA registry after the established declarative forms, so pre-existing form indices remain stable: `clc` `F8`, `stc` `F9`, `cmc` `F5`, `cld` `FC`, `std` `FD`, `cli` `FA`, `sti` `FB`, `hlt` `F4`, `int3` `CC`, `int1` `F1`, `leave` `C9`, `retf` `CB`, `pushfq` `9C`, `popfq` `9D`, `sahf` `9E`, `lahf` `9F`, `cdqe` `48 98`, `cqo` `48 99`, `cpuid` `0F A2`, `rdtsc` `0F 31`, `rdmsr` `0F 32`, `wrmsr` `0F 30`, `rdpmc` `0F 33`, `ud2` `0F 0B`, `emms` `0F 77`, `sysenter` `0F 34`, `sysexit` `0F 35`, `clts` `0F 06`, `invd` `0F 08` and `wbinvd` `0F 09`. Each rejects any operand with `E_SYNTAX` without replacing prior output and each spelling is reserved as a label identifier (`E_IDENTIFIER`); an `EQU` declaration of one of these spellings is rejected with `E_SYNTAX` because the token classifies as the fixed instruction first. `instructions.no_operand` publishes the complete 33-mnemonic inventory. Exact bytes are pinned by `tests/fixed-opcodes-v1.asm` (44 bytes) and asserted by `test.sh`/`windows/test.ps1`; `tools/contract-audit.sh` checks the EBNF `no_operand` rule, the live inventory, the appended descriptor and the IR v4 contract.

The remaining contract IDs are: 0 specialized handler, 1 zero operands, 2 typed data expression list, 3 same-width GPR register/register or immediate, 4 label target, 5 single GPR r8/r64, and 6 stack register or PUSH immediate. Encoding strategy IDs are: 0 specialized handler, 1 fixed opcode bytes, 2 opcode plus register low three bits and REX.B, 3 ALU register/immediate template, 4 TEST register/immediate template, 5 rel8/rel32 branch relaxation, 6 Group-3 opcode extension, 7 CALL rel32, and 8 typed-data little-endian.

This is an incremental declarative engine, not a universal x86 encoder. The handler ID remains active, and specialized handlers still implement most operand validation and encoding. `form_id=0` marks remaining specialized forms. Do not infer that arbitrary instructions can be generated from an ISA row. The live feature manifest schema v30 is authoritative for the published contract.

## Memory displacement encoding policy

For a legal x86-64 memory operand, RUASM chooses the shortest architectural displacement encoding: no displacement when the addressing form permits it; signed `disp8` for values from -128 through +127; signed `disp32` otherwise. Addressing forms based on RBP/R13 encode a zero displacement when required by ModR/M. This is an encoding-selection rule; it does not change the effective address or instruction semantics. The policy is covered by `tests/memory-displacement-boundaries-v1.asm` and the 79-byte FASM reference fixture.

The implementation remains a partial x86-64 integer assembler and is not FASM-equivalent. The full instruction-family and assembler-product gaps are catalogued in `docs/X86-ISA-COVERAGE-BASELINE.md`.


## 17. Complete low-byte GPR aliases (RUASM 1.9.0)

The `r8` register class contains 16 architectural low-byte aliases in architectural encoding order: `al`, `cl`, `dl`, `bl`, `spl`, `bpl`, `sil`, `dil`, `r8b`, `r9b`, `r10b`, `r11b`, `r12b`, `r13b`, `r14b`, `r15b`. The 64-bit register `r8` is a member of `r64`, not `r8`.

`SPL`, `BPL`, `SIL` and `DIL` require a REX prefix even when its extension bits are zero. `R8B`–`R15B` require the relevant REX.B and/or REX.R bit according to their ModR/M position. High-byte registers `AH`, `CH`, `DH` and `BH` remain unsupported; their encodings conflict with any REX prefix. The assembler rejects these high-byte names instead of silently treating them as aliases.

All previously implemented `r8` operand forms use this inventory: register/register, immediate, supported register-memory and memory-register forms, unary, shifts/rotates, Group-3 multiply/divide and `MOVZX`/`MOVSX` sources. This does not extend the other operand-width families or add memory forms where the feature manifest does not list them. `register_model.low_byte_alias_policy` publishes the forced-REX and extended-register rules. For `mov r8,imm8`, accept unsigned `0..255` and signed `-128..-1` only; encode a negative value using its low-byte two's-complement pattern. Reject `-129` and `256` with `E_RANGE` rather than truncating.

The canonical conformance fixture is `tests/byte-registers-v1.asm`; it includes `MOV r8,r8` in addition to the existing byte-register forms. its expected bytes are compared with an independent GNU assembler oracle. Both Linux and Windows test harnesses compile the same source file and expected binary. A mixed-width negative fixture confirms that adding aliases does not weaken typed operand validation.


## 18. Deterministic condition-code generation

When generating a condition test, select the exact suffix from the semantic predicate and then select its canonical SETcc mnemonic from `instructions.setcc.conditions`. For zero/nonzero tests, prefer the canonical `sete`/`setne`; `setz`/`setnz` are accepted aliases. Keep the flag-producing instruction adjacent to its consumer unless intervening instructions are known not to change the required flags. Do not use mnemonic-presence as proof of operand support: SETcc has only `r8_or_memory`, not the full operand matrix that other instructions may have. The checked-in `tests/setcc-v1.asm` fixture is the canonical encoding example.


## CMOVcc (schema v30)

`instructions.cmovcc` is the exact accepted-form matrix. It uses the same 16 condition suffixes and `z`/`nz` aliases as SETcc. The destination and register source must have the same width; accepted widths are r16, r32 and r64. The source may instead be memory, whose width is inferred from the destination register. Memory-to-memory, immediate sources, r8 operands and mismatched register widths are rejected. Encoding is `0F 40+cc /r`. CMOVcc conditionally copies the source to the destination and does not modify flags. The canonical exact-byte fixture is `tests/cmovcc-v1.asm`.


## BSWAP, MOVZX and MOVSX (schema v30)

Read the live feature manifest, not ISA familiarity, to validate these forms. `instructions.byte_order` contains exactly `BSWAP r32` and `BSWAP r64`. `register_model.implemented_instruction_widths.BSWAP` is `r32,r64`. BSWAP takes one register and has no memory or 8/16-bit form.

`instructions.extend` enumerates the six destination/source-shape combinations for each of MOVZX and MOVSX: destination `r16`, `r32` or `r64`, with source either `r8` or `[mem]`. `instructions.extend_source` is normative: `source_width_bytes` is 1; `source_operand_forms` is `r8,memory`; `destination_widths` is `r16,r32,r64`; the width policy is `destination-register; memory source is implicitly byte`; encodings are `0F B6 /r` for MOVZX and `0F BE /r` for MOVSX. A memory source is always one byte, even when the destination is wider. Do not emit a size keyword in RUASM memory operands.

For register source forms, select a register from the live `registers.r8` array. `spl`, `bpl`, `sil`, and `dil` need REX even when no extension bit is needed. `r8b`–`r15b` use REX.B. For memory forms, use the normal indexed memory grammar and retain SIB, REX.X/REX.B and shortest legal displacement behavior. Reject byte destinations, wider register sources, immediate sources, high-byte registers, memory destinations and extra operands. The canonical golden fixture is `tests/bswap-movext-v1.asm`, whose 177 statements emit 788 bytes; the Linux and Windows harnesses compare against `tests/bswap-movext-v1.expected.bin`.


## BT/BTS/BTR/BTC (schema v30)

The live feature manifest exposes `instructions.bit_operations`. For `bt`, `bts`, `btr` and `btc`, use only matching-width `r16/r32/r64` register/register forms, register/immediate-byte forms, or memory/register forms whose memory width is inferred from the source register. Immediate values are limited to `0..255`. The register/immediate encodings are `0F BA /4..7 ib`; register/register and memory/register use `0F A3`, `0F AB`, `0F B3` and `0F BB`. Do not emit 8-bit forms, mismatched widths, memory/immediate, or LOCK prefixes. The CPU places the original selected bit in CF; BTS sets, BTR clears, BTC toggles and BT does not modify the destination. For memory bit strings, the CPU applies the bit-index element offset at execution time.

The exact-byte fixture is `tests/bit-operations-v1.asm`; its golden output is `tests/bit-operations-v1.expected.bin`. GNU `as` is an optional independent test oracle, not a production build dependency. RUASM 1.11.5 remains a partial x86-64 implementation and is not FASM-equivalent.
