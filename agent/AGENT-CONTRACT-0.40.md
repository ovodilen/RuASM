> RUASM 1.12.10 contract: the current compiler is built from the pinned RUASM 1.11.5 transition seed to a Stage1→Stage2→Stage3 fixed point. ROOT SEED 1.0.8 reproduces its own historical paired source/binary and builds legacy Stage0; it is not an independent root for the current compiler. RUASM 1.11.4 has a 196,607-byte source limit and rejects the current larger source with E_INPUT; do not claim direct 1.11.4→current-source bootstrap or independent dual bootstrap.

# RUASM Agent Contract 0.40

**Applies to:** RUASM 1.12.10  
**Interface:** native command line, feature JSON schema v40, diagnostic JSON, Statement IR v4, typed operand IR v1, Expression AST v1, GPR Widths v1, ALU/TEST GPR Widths v1, SETcc/CMOVcc, BSWAP, MOVZX/MOVSX and one-/two-/three-operand IMUL  
**Compatibility:** fail closed on an unknown schema or an unadvertised operand form.

## Port I/O instructions (schema v40)

The compiler accepts all 12 base x86 `in` and `out` forms:
- `in al|ax|eax, imm8` and `in al|ax|eax, dx`
- `out imm8, al|ax|eax` and `out dx, al|ax|eax`

The immediate port number is unsigned `0..255`. `AX` forms carry operand-size prefix `66`; `EAX` forms use the default 32-bit operand size. `RAX`, other GPRs, memory operands and out-of-range immediate ports are rejected. The compiler does not attempt to prove that execution is permitted by the current CPL/IOPL or operating-system policy; those are runtime processor privilege checks.

The machine-readable contract is `instructions.io` and `register_model.implemented_instruction_widths.IN/OUT` in feature schema v40. All 12 encodings are pinned by `tests/io-ports-v1.asm` and its hexadecimal exact-byte oracle.

## ALU/TEST memory forms (schema v40)

The compiler accepts register/memory and memory/register forms for `ADD`, `ADC`, `SBB`, `SUB`, `AND`, `OR`, `XOR`, `CMP`, and `TEST` at widths 8, 16, 32, and 64 bits. Exactly one operand is memory and the other is a same-width GPR. The register determines memory width (`memory.operand_width_policy = inferred-from-register`); no explicit memory-size qualifier is accepted.

Memory-to-memory, immediate-to-memory, memory-to-immediate, and mixed-width register/memory forms are rejected. The encoding uses the architectural x86 opcode direction bit: ALU destination-memory uses `r/m,reg`; destination-register uses `reg,r/m`. TEST is logically symmetric and emits the `84` byte opcode for r8 or `85` for r16/r32/r64. The address grammar and the existing memory operand IR are unchanged.

In schema v40, `instructions.alu` is a compact object with `mnemonics`, `widths` and `operand_forms`; its Cartesian product defines exactly 64 register/register and register/immediate combinations. `instructions.test` remains the exact 8-entry array. New memory forms are represented by compact cross-product objects `instructions.alu_memory` and `instructions.test_memory`: operation mnemonic(s), width classes and operand orders. This advertises 64 additional ALU forms and 8 additional TEST forms without duplicating every string. The feature manifest is an exact accepted-form contract, not a claim that the complete x86 ISA or FASM feature set is implemented.

## SETcc and compact ALU matrix (schema v40)

`instructions.alu` is no longer a 64-element string array. Read its three dimensions and enumerate only their Cartesian product: eight operation names, four widths and two operand forms (`register,register`, `register,immediate`). Do not infer memory combinations from this matrix; those are in `alu_memory`/`test_memory`.

`instructions.setcc` publishes all 16 condition suffixes in architectural opcode order and the alias mapping `z -> e`, `nz -> ne`. Each of the 18 accepted mnemonic spellings takes exactly one destination of form `r8_or_memory`; memory width is one byte. The encoding is `0F 90+cc /0`. The exact destination class is one of the 16 names in `registers.r8` or a memory operand accepted by the existing address grammar. High-byte registers (`ah`, `ch`, `dh`, `bh`), wider registers, immediates and multiple operands are invalid.

SETcc reads CPU status flags and writes `1` or `0`; it does not alter flags. Use it only when the preceding instruction is known to establish the intended flags. The CPU, not the compiler, evaluates the predicate at runtime. The suffix predicates match the corresponding Jcc conditions. `setz` is an alias for `sete`; `setnz` is an alias for `setne`.

The compact matrix and SETcc metadata are intentionally structured so an agent can validate operand classes before emitting source. Treat schema v24’s `instructions.alu` array as an older contract; never apply v26 object access to v24 data.

## Discover the compiler contract

Run these commands before generating source:

```sh
./ruasm --version=json
./ruasm --features=json
```

`--version=json` uses schema 1. `--features=json` uses schema 40. Verify compiler version, host, target, output format, source and statement limits, symbol limits, directives, registers, register width model, instruction forms, branch policy and the `intermediate_representation` object, including typed operand and Expression AST metadata.

## Statement IR v4

The compiler constructs one packed 8-byte record per physical source line. This is an internal implementation contract, not user-authored syntax:

| Bit range | Field | Meaning |
|---|---|---|
| 0..19 | `source_offset_u20` | Byte offset from the beginning of the source; the 1048575-byte source limit fits |
| 20..27 | `kind_u8` | Statement classification |
| 28..35 | `isa_index_u8` | Index in the ISA table (256-slot registry) |

Kinds are `0` blank/comment, `1` label, `2` EQU, `3` data, `4` instruction and `255` unknown. The ISA table is the single source of operand-form and encoding metadata; IR stores the index and does not duplicate these bytes. Unknown lines are not silently accepted: the normal parser remains responsible for their diagnostic. The main source pass uses the cached ISA index rather than searching the mnemonic table again.

**Typed operand IR v1 is intentionally partial.** It caches r64/r8/r32/r16 registers, including all 16 low-byte names in the r8 class, decomposes memory base/index/scale, and builds Expression AST v1 for instruction immediates and memory displacements. The AST is an internal compiler representation; agents still write the documented source grammar and should not generate IR records.

## Emit canonical source

- Use one statement per physical line.
- Source syntax is case-sensitive. Emit lowercase mnemonics, `db`, `dw`, `dd`, `dq`, `equ` and register names.
- Use ASCII identifiers. Labels are written alone as `name:`; trailing instructions on the same line are invalid.
- Use only operand forms advertised by the live feature manifest.
- For conditional branches, use a label target and one of the 16 `jcc` mnemonics or aliases `jz`/`jnz`; direct `call label` is rel32-only and is not covered by conditional-branch relaxation. Indirect `jmp r64`, `jmp [mem64]`, `call r64` and `call [mem64]` are separate fixed-size forms. Read `instructions.branches`, `instructions.branch_relaxation` and `instructions.indirect_branches` rather than infer support from x86 mnemonic familiarity.
- `DB`, `DW`, `DD` and `DQ` accept comma-separated expressions and emit 1, 2, 4 or 8 little-endian bytes per value. Out-of-range values return `E_RANGE`; values are never silently truncated.

## Resolve symbols deterministically

`EQU`-to-`EQU` dependencies are resolved with Kahn topological sorting. Labels are excluded from that graph because their values depend on layout. The ordering and tie-break policy are part of the live `symbols.dependency_graph` feature contract. Cycles return `E_EQU_CYCLE`; unknown names return `E_UNDEFINED_SYMBOL`. The graph does not replace fixed-point layout or branch relaxation.

## Symbol capacity

The shared label/EQU namespace accepts at most 2048 declarations. The limit applies to the combined total, not separately to labels and EQU names. The 2049th unique declaration returns `E_SYMBOL_LIMIT` at that declaration's source position. The 2048-entry EQU dependency graph is bounded to 2048 nodes and a 2048-by-2048 directed-edge bit matrix. Agents should read `symbols.max_count` and `symbols.max_iterations` from the live feature manifest rather than hard-code these limits.

## Validate before publishing output

```sh
./ruasm program.asm --check --diagnostics=json
./ruasm program.asm -o program.bin --quiet
```

Read the exit status and parse diagnostics from stderr. A failed compilation must not replace a prior output file. `--time` reports process elapsed time, layout passes and short-branch count; it is not a pure inner-loop throughput measurement.

## Versioned machine-readable documents

| Command | Schema | Purpose |
|---|---:|---|
| `--version=json` | 1 | Compiler identity, host, target and output format |
| `--features=json` | 40 | Language limits, Statement IR v4, typed operand IR v1, Expression AST v1, GPR width model, operand forms, graph policy and ISA metadata |
| `--diagnostics=json` | 1 | Stable diagnostic code, message and optional source location |

The Linux feature snapshot is `tests/expected.features.json`; Windows reports `windows-x86_64`. The running compiler is authoritative.

## Implemented boundary and omissions

Only forms in the live feature manifest are implemented. The eight-byte ISA table drives a limited set of fixed, register and selected register-memory forms; SETcc and CMOVcc remain specialized handlers and do not acquire a declarative descriptor merely because they are listed. The ISA is still a limited x86-64 integer subset. RUASM 1.12.10 is not FASM-equivalent and does not provide the full x86-64 ISA, relocatable objects, relocations, a linker, macros/modules, procedure/ABI declarations, debugger or OS SDK. Never infer a missing feature from a mnemonic family or from the long-term roadmap.

## Minimal agent workflow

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

Each physical source statement reserves a 16-byte typed-operand row with two 8-byte operand slots at offsets 0 and 8. Register kinds 1 and 2 cache r64/r8 class and index. Kind 3 is a memory operand source span with cached base register, optional index register, scale and index flag. Kind 4 is an immediate-expression source span. The memory-node layout and operand-node fields were introduced in schema v16 and are retained in the live schema v40 contract.

Expression AST v1 uses 16-byte nodes, at most 1048576 nodes per compilation. It supports the existing expression operators only: unary `+`/`-`, binary `+`, `-`, `<<`, `>>`, `&`, `|`, parentheses, decimal/hex literals and symbols. Node kinds, operator codes, payload layout and operand metadata were introduced in `intermediate_representation.expression_ast` in schema v16 and are retained in the live schema v40 contract. The live AST scope is `instruction_immediate`, `memory_displacement`, `EQU`, `DB`, `DW`, `DD` and `DQ`. `legacy_expression_paths` is empty.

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

The live feature contract is schema v40. `instructions.alu` compactly defines 64 exact register/register and register/immediate combinations; `instructions.test` retains 8. The new `instructions.alu_memory` object defines the cross-product of eight ALU mnemonics, four widths and two operand orders (64 forms). `instructions.test_memory` defines TEST at the same four widths and two operand orders (8 forms). `memory.operand_width_policy` is `inferred-from-register`. Treat the matrix objects and remaining arrays together as the complete accepted-form inventory; do not infer additional forms from mnemonic or register-name recognition.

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

The live `instructions.branches` inventory is authoritative for direct label branches. `instructions.branch_relaxation.relaxed_mnemonics` enumerates the forms that can shrink from signed rel32 to signed rel8 during monotonic fixed-point layout. Direct `call label` remains signed rel32. `instructions.indirect_branches` is the separate authority for `jmp r64`, `jmp [mem64]`, `call r64` and `call [mem64]`; these are fixed-size `FF /4` or `FF /2` forms and are not relaxed. `isa_model.declarative_forms` publishes each conditional branch descriptor as `{"operand_form":"label","descriptor_kind":"jcc_relaxation","descriptor_hex":"NNMM"}`: the first byte is the second byte of the near `0F 8x` opcode and the second byte is the short `7x` opcode. This is metadata, not emitted bytes; the encoder constructs the final displacement.

Condition evaluation is architectural x86 behavior: JO/JNO test OF; JB/JAE test CF; JE/JNE test ZF; JBE/JA test CF or ZF; JS/JNS test SF; JP/JNP test PF; JL/JGE compare SF with OF; JLE/JG combine ZF with SF/OF. RUASM assembles the branch and does not statically evaluate runtime flags.


## 14. Group-3 declarative descriptors (Beta10; retained in Beta12)

The live `isa_model.declarative_forms` array now publishes the four existing one-register Group-3 forms: `mul`, `imul`, `div` and `idiv`. Each record has `operand_form: "gpr_single"`, `descriptor_kind: "group3_opcode_extension"`, and a two-byte `descriptor_hex`: `f604` (MUL), `f605` (IMUL), `f606` (DIV), `f607` (IDIV). The first byte is the byte-register opcode base F6; the second byte is the ModR/M `/digit` extension. For r8 operands the encoder uses F6; r16 uses 66 F7; r32 uses F7; r64 uses REX.W F7. R8–R15 set REX.B at all widths. SPL/BPL/SIL/DIL force a bare REX prefix, and high-byte aliases remain unsupported. The descriptor is metadata, not a byte sequence to append verbatim.

Each one-operand Group-3 instruction accepts exactly one r8/r16/r32/r64 GPR operand. Memory operands, immediate operands and high-byte aliases remain unsupported by these one-operand records. RUASM 1.12.9 adds a separate two-operand `IMUL` form documented in section 28, and RUASM 1.12.10 adds a separate three-operand immediate form documented in section 29; neither changes the one-operand Group-3 descriptors. Operand parsing, register-class validation and final ModR/M construction remain in the specialized Group-3 handler. The live `instructions.multiply_divide` inventory and `register_model.implemented_instruction_widths` publish all 16 accepted one-operand mnemonic/width combinations.


## 15. Unified Expression AST (Beta11)

All expression-bearing contexts use Expression AST v1. Beta11 routes them through the same builder and evaluator: instruction immediates, memory displacements, `EQU`, `DB`, `DW`, `DD` and `DQ`. The generic cache is indexed by the expression's absolute source-byte offset from the original source buffer. Each cache entry is 8 bytes, addressed at four times that offset, and stores the AST range metadata; distinct expression starts are at least two bytes apart, so entries do not overlap. The fixed capacity is 1048576 source positions, matching the 1048575-byte input limit plus the zero-based offset contract.

The first encounter builds an immutable postorder AST. Later visits—including repeated EQU graph evaluation and layout passes—reuse that AST and resolve symbol values against the current symbol table. Do not cache the numeric value of a symbol or assume that forward labels are stable before branch relaxation converges. The cache stores syntax structure, not evaluated results.

The language grammar and operator set are unchanged. Unary `+`/`-`, binary `+`, `-`, `<<`, `>>`, `&`, `|`, decimal and hexadecimal literals, symbols and parentheses share one parser/evaluator across all seven contexts. Existing exact-byte and failure-atomicity behavior is retained.


## 16. Declarative ISA Engine v1 (Beta12)

Beta12 widens the shared ISA registry record from 6 to 8 bytes. The layout is: `name_offset_low_u8`, `handler_id_u8`, `form_id_u8`, `descriptor_length_u8`, `descriptor_byte0_u8`, `descriptor_byte1_u8`, `name_offset_high_u8`, `reserved_u8`. RUASM 1.12.0 widens the mnemonic-name offset to 16 bits so the registry can grow past the 255-byte literal pool; the `operand_contract_id` and `encoding_strategy_id` are derived from `form_id` through two eight-byte tables (`isa_contract_by_form`, `isa_strategy_by_form`) and are published unchanged in `isa_model.operand_contracts` and `isa_model.encoding_strategies`.

RUASM 1.12.0 appends 30 fixed-opcode zero-operand records to the shared eight-byte ISA registry after the established declarative forms, so pre-existing form indices remain stable: `clc` `F8`, `stc` `F9`, `cmc` `F5`, `cld` `FC`, `std` `FD`, `cli` `FA`, `sti` `FB`, `hlt` `F4`, `int3` `CC`, `int1` `F1`, `leave` `C9`, `retf` `CB`, `pushfq` `9C`, `popfq` `9D`, `sahf` `9E`, `lahf` `9F`, `cdqe` `48 98`, `cqo` `48 99`, `cpuid` `0F A2`, `rdtsc` `0F 31`, `rdmsr` `0F 32`, `wrmsr` `0F 30`, `rdpmc` `0F 33`, `ud2` `0F 0B`, `emms` `0F 77`, `sysenter` `0F 34`, `sysexit` `0F 35`, `clts` `0F 06`, `invd` `0F 08` and `wbinvd` `0F 09`. Each rejects any operand with `E_SYNTAX` without replacing prior output and each spelling is reserved as a label identifier (`E_IDENTIFIER`); an `EQU` declaration of one of these spellings is rejected with `E_SYNTAX` because the token classifies as the fixed instruction first. `instructions.no_operand` publishes the complete 58-mnemonic inventory. Exact bytes are pinned by `tests/fixed-opcodes-v1.asm` (85 bytes for all 58 no-explicit-operand instructions) and asserted by `test.sh`/`windows/test.ps1`; `tools/contract-audit.sh` checks the EBNF `no_operand` rule, the live inventory, the appended descriptor and the IR v4 contract.

The remaining contract IDs are: 0 specialized handler, 1 zero operands, 2 typed data expression list, 3 same-width GPR register/register or immediate, 4 label target, 5 single GPR r8/r16/r32/r64, and 6 stack register (`r16`/`r64`) or PUSH immediate (`imm8`/`imm32`). Encoding strategy IDs are: 0 specialized handler, 1 fixed opcode bytes, 2 opcode plus register low three bits and REX.B, 3 ALU register/immediate template, 4 TEST register/immediate template, 5 rel8/rel32 branch relaxation, 6 Group-3 opcode extension, 7 CALL rel32, and 8 typed-data little-endian.

This is an incremental declarative engine, not a universal x86 encoder. The handler ID remains active, and specialized handlers still implement most operand validation and encoding. `form_id=0` marks remaining specialized forms. Do not infer that arbitrary instructions can be generated from an ISA row. The live feature manifest schema v40 is authoritative for the published contract.

## Memory displacement encoding policy

For a legal x86-64 memory operand, RUASM chooses the shortest architectural displacement encoding: no displacement when the addressing form permits it; signed `disp8` for values from -128 through +127; signed `disp32` otherwise. Addressing forms based on RBP/R13 encode a zero displacement when required by ModR/M. This is an encoding-selection rule; it does not change the effective address or instruction semantics. The policy is covered by `tests/memory-displacement-boundaries-v1.asm` and the 79-byte FASM reference fixture. The absolute operand is exempt: `[disp32]` always encodes a four-byte displacement, including `[0]` and small values.

## Absolute memory addressing (`[disp32]`, schema v40)

`memory.absolute_disp32` is the exact contract: syntax `[disp32]`, operand kind 3, base-register sentinel index 16, displacement `signed-32-bit`, sign extension `to-64-bits`, encoding `modrm_mod00_rm100_sib_base101_index100_disp32`, address range `[-2147483648, 2147483647]`.

Use the absolute form wherever the same instruction family already accepts a memory operand in the same position and width: MOV load/store, ALU and TEST register/memory pairs, LEA, MOVZX/MOVSX byte sources, BT/BTS/BTR/BTC memory/register, SETcc destinations and CMOVcc sources. The register operand still determines the data width. Do not emit a size keyword; RUASM has no `byte`/`word`/`dword`/`qword` operand qualifiers.

The encoder emits ModR/M `mod=00`, `r/m=100`, SIB `scale=00`, `index=100`, `base=101`, then the four displacement bytes least-significant first. Emit `66` for a 16-bit data operand before any REX byte, REX.W for 64-bit data, REX.R when the register operand is r8–r15/r8b–r15b, and a bare REX for `spl`/`bpl`/`sil`/`dil`. Preserve the `0F` prefix for two-byte opcodes.

## MOV r64,imm64 immediate width (schema v40)

`MOV` with a 64-bit destination additionally accepts immediate values outside the signed 32-bit range. Values in `-2147483648..2147483647` keep the existing seven-byte `REX.W C7 /0 imm32` encoding; values from `2147483648` through `0xFFFFFFFFFFFFFFFF` emit the ten-byte `REX.W B8+rd imm64` encoding, with the immediate in little-endian order. Literals that fit unsigned 64-bit only (including negative literals below `-2147483648`, whose two's complement is `0xFFFFFFFF00000000` and above) encode as movabs, never as a truncated form. A literal outside `0..0xFFFFFFFFFFFFFFFF` is `E_RANGE`, atomically rejected with no output published or replaced. `r8`, `r16`, `r32` destinations do not accept wider immediates: their ranges are unchanged (`0..255`/`-128..-1`, `0..65535`, `0..4294967295`). The live manifest already lists `r64,imm` in `instructions.mov`; the exact 125-byte golden fixture is `tests/64-bit-immediate-r64-v1.asm` / `tests/64-bit-immediate-r64-v1.expected.bin`, and `tests/oracles/64-bit-immediate-r64-v1.S` regenerates the bytes with GNU `as --64` + `objcopy`; test.sh and windows/test.ps1 compare the exact bytes and atomically reject out-of-range immediates.

Reject displacements outside the signed 32-bit range with `E_RANGE` and do not publish or replace output. Do not silently turn `0x80000000` or `0xFFFFFFFF` into a negative displacement. Reject `[disp32+index*scale]`, missing brackets and empty brackets; only the absolute displacement expression is allowed inside the brackets, and the expression may reference labels or `EQU` constants. The golden fixture is `tests/absolute-memory-v1.asm` with `tests/absolute-memory-v1.expected.bin` (291 bytes, GNU `as --64` oracle); both harnesses compare it byte-for-byte and check atomic rejection of out-of-range, base-less-index and malformed forms.

The implementation remains a partial x86-64 integer assembler and is not FASM-equivalent. The full instruction-family and assembler-product gaps are catalogued in `docs/X86-ISA-COVERAGE-BASELINE.md`.


## 17. Complete low-byte GPR aliases (RUASM 1.9.0)

The `r8` register class contains 16 architectural low-byte aliases in architectural encoding order: `al`, `cl`, `dl`, `bl`, `spl`, `bpl`, `sil`, `dil`, `r8b`, `r9b`, `r10b`, `r11b`, `r12b`, `r13b`, `r14b`, `r15b`. The 64-bit register `r8` is a member of `r64`, not `r8`.

`SPL`, `BPL`, `SIL` and `DIL` require a REX prefix even when its extension bits are zero. `R8B`–`R15B` require the relevant REX.B and/or REX.R bit according to their ModR/M position. High-byte registers `AH`, `CH`, `DH` and `BH` remain unsupported; their encodings conflict with any REX prefix. The assembler rejects these high-byte names instead of silently treating them as aliases.

All previously implemented `r8` operand forms use this inventory: register/register, immediate, supported register-memory and memory-register forms, unary, shifts/rotates, Group-3 multiply/divide and `MOVZX`/`MOVSX` sources. This does not extend the other operand-width families or add memory forms where the feature manifest does not list them. `register_model.low_byte_alias_policy` publishes the forced-REX and extended-register rules. For `mov r8,imm8`, accept unsigned `0..255` and signed `-128..-1` only; encode a negative value using its low-byte two's-complement pattern. Reject `-129` and `256` with `E_RANGE` rather than truncating.

The canonical conformance fixture is `tests/byte-registers-v1.asm`; it includes `MOV r8,r8` in addition to the existing byte-register forms. its expected bytes are compared with an independent GNU assembler oracle. Both Linux and Windows test harnesses compile the same source file and expected binary. A mixed-width negative fixture confirms that adding aliases does not weaken typed operand validation.


## 18. Deterministic condition-code generation

When generating a condition test, select the exact suffix from the semantic predicate and then select its canonical SETcc mnemonic from `instructions.setcc.conditions`. For zero/nonzero tests, prefer the canonical `sete`/`setne`; `setz`/`setnz` are accepted aliases. Keep the flag-producing instruction adjacent to its consumer unless intervening instructions are known not to change the required flags. Do not use mnemonic-presence as proof of operand support: SETcc has only `r8_or_memory`, not the full operand matrix that other instructions may have. The checked-in `tests/setcc-v1.asm` fixture is the canonical encoding example.


## CMOVcc (schema v40)

`instructions.cmovcc` is the exact accepted-form matrix. It uses the same 16 condition suffixes and `z`/`nz` aliases as SETcc. The destination and register source must have the same width; accepted widths are r16, r32 and r64. The source may instead be memory, whose width is inferred from the destination register. Memory-to-memory, immediate sources, r8 operands and mismatched register widths are rejected. Encoding is `0F 40+cc /r`. CMOVcc conditionally copies the source to the destination and does not modify flags. The canonical exact-byte fixture is `tests/cmovcc-v1.asm`.


## BSWAP, MOVZX and MOVSX (schema v40)

Read the live feature manifest, not ISA familiarity, to validate these forms. `instructions.byte_order` contains exactly `BSWAP r32` and `BSWAP r64`. `register_model.implemented_instruction_widths.BSWAP` is `r32,r64`. BSWAP takes one register and has no memory or 8/16-bit form.

`instructions.extend` enumerates the six destination/source-shape combinations for each of MOVZX and MOVSX: destination `r16`, `r32` or `r64`, with source either `r8` or `[mem]`. `instructions.extend_source` is normative: `source_width_bytes` is 1; `source_operand_forms` is `r8,memory`; `destination_widths` is `r16,r32,r64`; the width policy is `destination-register; memory source is implicitly byte`; encodings are `0F B6 /r` for MOVZX and `0F BE /r` for MOVSX. A memory source is always one byte, even when the destination is wider. Do not emit a size keyword in RUASM memory operands.

For register source forms, select a register from the live `registers.r8` array. `spl`, `bpl`, `sil`, and `dil` need REX even when no extension bit is needed. `r8b`–`r15b` use REX.B. For memory forms, use the normal indexed memory grammar and retain SIB, REX.X/REX.B and shortest legal displacement behavior. Reject byte destinations, wider register sources, immediate sources, high-byte registers, memory destinations and extra operands. The canonical golden fixture is `tests/bswap-movext-v1.asm`, whose 177 statements emit 788 bytes; the Linux and Windows harnesses compare against `tests/bswap-movext-v1.expected.bin`.


## BT/BTS/BTR/BTC (schema v40)

The live feature manifest exposes `instructions.bit_operations`. For `bt`, `bts`, `btr` and `btc`, use only matching-width `r16/r32/r64` register/register forms, register/immediate-byte forms, or memory/register forms whose memory width is inferred from the source register. Immediate values are limited to `0..255`. The register/immediate encodings are `0F BA /4..7 ib`; register/register and memory/register use `0F A3`, `0F AB`, `0F B3` and `0F BB`. Do not emit 8-bit forms, mismatched widths, memory/immediate, or LOCK prefixes. The CPU places the original selected bit in CF; BTS sets, BTR clears, BTC toggles and BT does not modify the destination. For memory bit strings, the CPU applies the bit-index element offset at execution time.

The exact-byte fixture is `tests/bit-operations-v1.asm`; its golden output is `tests/bit-operations-v1.expected.bin`. GNU `as` is an optional independent test oracle, not a production build dependency. RUASM 1.12.10 remains a partial x86-64 implementation and is not FASM-equivalent.


## 20. RUASM 1.12.7 exact PUSH/POP contract

The live feature interface is schema v40. Read `instructions.stack`, `instructions.stack_memory` and `register_model.implemented_instruction_widths` rather than inferring stack support from the x86 mnemonic. The exact accepted list is `PUSH r64`, `PUSH r16`, `PUSH [mem64]`, `PUSH imm8`, `PUSH imm32`, `POP r64`, `POP r16`, `POP [mem64]`. Both PUSH and POP register-width arrays are exactly `[r16, r64]`.

`PUSH r16` / `POP r16` accept all 16 names `ax`, `cx`, `dx`, `bx`, `sp`, `bp`, `si`, `di`, `r8w`–`r15w`; encoding prepends `66` and adds `41` for extended registers. `PUSH r64` / `POP r64` accept all 16 r64 GPRs. PUSH immediates must fit signed imm8 or signed imm32 and are sign-extended by x86-64; POP has no immediate form.

`PUSH [mem64]` encodes `FF /6` and `POP [mem64]` encodes `8F /0`. The memory operand follows the shared addressing contract: `[base+index*scale+disp32]`, the RSP/RBP special cases, extended base/index registers and absolute `[disp32]`. The stack memory width is fixed at 64 bits; do not add a size qualifier and do not emit an operand-size prefix.

Do not emit `PUSH r32` or `POP r32` in 64-bit mode: they are rejected with `E_SYNTAX`. Do not infer other memory or immediate stack forms; only the eight forms in `instructions.stack` are accepted. A failed stack form must not replace an existing output file. The 80-byte exact-byte fixture `tests/isa-stack-r16.asm` and the 136-byte `tests/stack-memory-v1.asm` are run by both `test.sh` and `windows/test.ps1`.

## 21. Implicit-operand zero-operand instructions

`instructions.no_operand` is exactly 58 tokens in RUASM 1.12.10. Some have architectural implicit operands/state. In particular, `MOVS*`, `CMPS*`, `SCAS*`, `STOS*` and `LODS*` access RSI/RDI and accumulator state as defined by `spec/SEMANTICS-0.35.md`; each source instruction executes one element. Do not invent `REP`/`REPE`/`REPNE` prefixes, which are not implemented. For the full per-mnemonic opcode and side-effect table, use `spec/SEMANTICS-0.35.md`.

## 22. Authority and versioning

The current normative documents are `spec/grammar-0.29.ebnf`, `spec/RUASM-LANGUAGE-SPEC-0.39.md`, `spec/SEMANTICS-0.35.md`, this Agent Contract 0.40, and `agent/schemas/ruasm-features-v40.schema.json`. Schema v40 is the JSON structure version; document revisions are independently versioned. The running compiler's `--features=json` output is the accepted-form authority. Any mismatch is a defect: update implementation, feature report, grammar, semantics, positive exact-byte test and negative-contract test in the same patch.


## 23. RUASM 1.12.3 RET imm16 contract

`RET` accepts exactly two source forms: `RET`, which encodes `C3`, and `RET imm16`, which encodes `C2` followed by the immediate in little-endian order (`C2 iw`). The immediate is an unsigned 16-bit value: `0..65535` is accepted, and any other value returns `E_RANGE` without publishing output. `RET rax`, a label operand, a second operand and every other operand class return `E_SYNTAX`. Do not emit `RET` with a sign-extended or truncated immediate, and do not infer a `RET imm32`, `RET r64` or memory `RET` form.

Read `instructions.branches`, which contains `RET imm16`, and the `instructions.ret_immediate` object (`operand_form` `imm16`, `range` `[0, 65535]`, `encoding_hex` `c2 iw`, `byte_order` `little-endian`, `signed` `false`) instead of guessing from the mnemonic. The exact-byte fixture is `tests/ret-imm16.asm` with `tests/ret-imm16.expected.bin`; both `test.sh` and `windows/test.ps1` compare it byte-for-byte and also run the negative contract.


## 26. RUASM 1.12.3 Group-3 width contract

`MUL`, `IMUL`, `DIV` and `IDIV` each take exactly one register operand in their Group-3 forms. The only accepted widths are r8, r16, r32 and r64. Use the complete live `instructions.multiply_divide` array and the four corresponding entries in `register_model.implemented_instruction_widths`; do not infer acceptance from the mnemonic alone. For r16, emit semantics via operand-size prefix `66`; for r32 use default operand size; for r64 use REX.W. R8–R15 require REX.B. These Group-3 forms reject memory, immediate, high-byte and multi-operand input; the separate `IMUL dst,src` form is covered by section 28. The legacy names `ah`, `bh`, `ch` and `dh` are not recognized register aliases; when undeclared they fail through normal symbol resolution with `E_UNDEFINED_SYMBOL` (not `E_SYNTAX`). Agents must select byte registers only from the live `registers.r8` array. `tests/group3-widths-v1.asm` is the exact-byte golden fixture.


## RUASM 1.12.7 implementation qualification

RUASM 1.12.7 does not add or remove accepted source forms. It preserves the v0.35 grammar and v0.31 semantic contract while tightening the compiler's internal memory layout: each statement's typed-operand cache uses a 16-byte row for its two 8-byte operand nodes. The layout-cycle detector compares exact short-branch bitmaps in addition to the prior layout metadata, and the EQU dependency matrix is not redundantly cleared after process-start BSS zeroing. These are compiler implementation details; agents must continue to generate source using the documented language and live feature manifest, never internal IR records.


## 27. RUASM 1.12.8 indirect JMP/CALL contract

Read `instructions.indirect_branches` in schema v40 rather than inferring support from x86 familiarity. The object advertises exactly two mnemonics (`JMP`, `CALL`), two operand forms (`r64`, `[mem64]`), fixed `width_bytes` 8, encodings `JMP` = `FF /4` and `CALL` = `FF /2`, the shared base/index/scale/disp32 and absolute `[disp32]` addressing model, fixed-qword width policy, fixed-size near encoding and an explicit `unsupported` list.

The accepted source forms are `jmp r64`, `jmp [mem64]`, `call r64` and `call [mem64]`. Register operands use all 16 r64 names; `r8`–`r15` add `REX.B` and encode ModR/M `11 100 rrr` or `11 010 rrr`. Memory operands use the same encoder and special cases as the other memory families (RSP/RBP base, disp8/disp32, index and scale, extended base/index, absolute `[disp32]`). The width is fixed at 64 bits; do not add a size qualifier and do not emit an operand-size prefix.

`CALL` pushes the 8-byte return address and decrements RSP; `JMP` does not touch the stack. Neither modifies the status flags. The indirect forms are fixed-size and are not part of rel8/rel32 relaxation; direct `jmp label` and `call label` remain in `instructions.branches`.

Reject `r32`, `r16`, `r8`, far/segment transfers, size-qualified memory operands, extra operands, malformed brackets, invalid scales and out-of-range displacements with `E_SYNTAX` or `E_RANGE`; a failed form must not publish or replace output. Exact bytes are pinned by `tests/indirect-branch-v1.asm` and `tests/indirect-branch-v1.expected.bin` (234 bytes, 70 forms); `tests/oracles/verify-indirect-branch-v1.sh` reproduces the golden bytes with GNU `as`/`objcopy` where available. Both `test.sh` and `windows/test.ps1` compare the complete output byte-for-byte and run the negative contract.

## 28. RUASM 1.12.9 two-operand IMUL contract

Read `instructions.imul_operands` in schema v40 rather than inferring support from x86 familiarity. The object advertises exactly one mnemonic (`IMUL`), the six accepted operand pairs `r16,r16`, `r16,[mem]`, `r32,r32`, `r32,[mem]`, `r64,r64` and `r64,[mem]`, encoding `0F AF /r`, a destination-register width policy, and an explicit `unsupported` list.

The destination is r16, r32 or r64 and selects the operation width. A register source must have exactly the destination width. A memory source is read at the destination width and uses the shared base/index/scale/disp32 and absolute `[disp32]` addressing model; no size qualifier is accepted. The 16-bit form carries `66` before any REX byte, the 32-bit form uses the default operand size, and the 64-bit form carries `REX.W`. Extended destination/source/base registers set REX.R/REX.B and extended index registers set REX.X.

Reject `r8`, mismatched register widths, memory destinations, immediate sources, a third operand, malformed brackets, invalid scales and out-of-range displacements with `E_SYNTAX` or `E_RANGE`; a failed form must not publish or replace output. The one-operand `MUL`/`IMUL`/`DIV`/`IDIV` forms and bytes are unchanged. Exact bytes are pinned by `tests/imul-operands-v1.asm` and `tests/imul-operands-v1.expected.bin` (191 bytes, 34 forms); `tests/oracles/verify-imul-operands-v1.sh` reproduces the golden bytes with GNU `as`/`objcopy` where available. Both `test.sh` and `windows/test.ps1` compare the complete output byte-for-byte and run the negative contract.


## 29. RUASM 1.12.10 three-operand IMUL immediate contract

Read `instructions.imul_immediate` in schema v40. It advertises exactly one mnemonic (`IMUL`) and six accepted source patterns: `r16,r16,imm`, `r16,[mem],imm`, `r32,r32,imm`, `r32,[mem],imm`, `r64,r64,imm` and `r64,[mem],imm`. The destination width selects the operation width. A register source must match it; memory width is inferred from it. The third operand must be an immediate expression.

The compact encoding is `6B /r ib` when sign-extended imm8 preserves the requested value. Otherwise the full encoding is `69 /r iw` for r16 and `69 /r id` for r32/r64. The r64 full immediate is signed 32-bit and is sign-extended by the processor. The r16/r32 range follows the corresponding-width immediate bit-pattern policy. The emitted immediate is little-endian. `REX.W` is required for r64 and `66` for r16; the shared ModR/M, REX and memory rules apply.

Do not confuse this with the two-operand `IMUL dst,src` contract in section 28: the three-operand instruction computes `src * imm`, not `dst * src * imm`. `imul rax,5` is not accepted. Reject r8, mismatched register widths, memory destination, non-immediate third operand, a fourth operand and out-of-range values. A failed form must not publish or replace an existing output. The 82-byte exact-byte fixture `tests/imul-immediate-v1.asm` is independently reproduced by FASM 1.73.35 and GNU `as`/`objcopy`; Linux and Windows test harnesses compare the complete output bytes and run invalid-form atomicity checks.
