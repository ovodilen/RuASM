# RUASM Semantic Notes 0.35

This companion defines RUASM-level meaning for the implemented subset. Machine-state effects and flags follow the x86-64 architecture for the selected instruction encoding. RUASM does not add an alternative virtual-machine execution model.

## Source-level entities

- **Output offset:** byte position in the flat output, beginning at zero.
- **Label:** binds a name to the current output offset; emits no bytes.
- **`equ` symbol:** binds a name to the evaluated 64-bit integer expression; emits no bytes.

Direct branch instructions (`jmp label`, `call label` and all supported conditional `jcc` forms) require a label declaration as their target. An `equ` constant is not a direct branch target, even when its numeric value equals a valid output offset. The indirect forms `jmp r64`, `jmp [mem64]`, `call r64` and `call [mem64]` take a register or memory target and do not use a label.
- **Data element:** `db`, `dw`, `dd` or `dq` emits exactly 1, 2, 4 or 8 bytes after unsigned range validation; bytes are written least-significant first (little-endian).
- **Instruction:** emits the selected x86-64 encoding for one supported operand form.

Symbols are case-sensitive. Labels and constants share the compiler's symbol table and must be unique. A symbol name is an ASCII identifier: the first byte is an ASCII letter or underscore; later bytes may also contain decimal digits. All fixed-table mnemonics and all exact SETcc/CMOVcc spellings (including aliases), the `db`, `dw`, `dd`, `dq` and `equ` directives, and register names are reserved and cannot be declared as symbols. NUL bytes are invalid source bytes and are rejected rather than treated as an implicit end-of-line marker.

## Typed data emission

For `db`, `dw`, `dd` and `dq`, each expression is evaluated as a 64-bit unsigned bit pattern and then checked against the directive's unsigned maximum before any bytes for that element are emitted. The accepted intervals are `0..255`, `0..65535`, `0..4294967295` and `0..18446744073709551615`. A value outside the selected interval produces `E_RANGE`; it is not truncated. Valid values are serialized little-endian: byte `i` is `(value >> (8*i)) & 255` for `i` in `0..width-1`.

## Expression evaluation

Expressions evaluate to unsigned 64-bit bit patterns. Decimal and hexadecimal integer literals must be in `0..2^64-1`; a literal outside that range is rejected with `E_RANGE`. Unary `+x` is `x`; unary `-x` is two's-complement negation modulo 2^64. Unary signs may be repeated (for example, `--1` evaluates to `1`) and are evaluated from right to left. Binary `+` and `-` wrap modulo 2^64. `&` and `|` are bitwise operations. `<<` is logical left shift; `>>` is logical right shift. Operators are left-associative within each precedence level as listed in the language specification.

Shift counts are checked before execution and must be in `0..63`; an out-of-range count produces `E_RANGE` and is never silently masked by the x86 processor. A left shift also produces `E_RANGE` if any set bit would be discarded from the 64-bit result. Right shift is logical.

During initial layout, a forward symbol may temporarily evaluate as zero. The compiler tracks unresolved EQU dependencies across layout passes. A dependency chain is accepted once every referenced symbol resolves; a stable cycle such as `a equ b` / `b equ a` is rejected even when its provisional values remain zero. A symbol still unknown in the final phase is an error.

This is bit-vector arithmetic, not checked mathematical-integer arithmetic. For example, `0xffffffffffffffff+1` evaluates to zero and `0-1` evaluates to `0xffffffffffffffff`. This wraparound is intentional and stable; it is distinct from a literal that itself exceeds `UINT64_MAX`, which is rejected.
Parentheses group one complete expression and may be nested. Nested expression evaluation is compositional: each parenthesized subexpression consumes only its own operands and contributes exactly one value to its parent. The parser's AST builder maintains a separate operand-stack base for each recursive expression frame; this is an implementation invariant and does not alter operator precedence, associativity or the resulting 64-bit value.

## Symbol dependency graph and layout

The compiler builds a directed graph over `equ` declarations. An edge `A -> B` exists when the expression for `A` references `B` and `B` is also an `equ` declaration. Label references are excluded from this graph because a label's value is its output offset and can change when instruction sizes or branch encodings change.

The graph is sorted with Kahn's topological algorithm. A node is ready when it has no unresolved outgoing dependency edges. Dependencies are evaluated before the declarations that use them. When multiple nodes are ready, the one with the lowest symbol-table index is selected. Duplicate references to the same `equ` declaration create one graph edge, not multiple edges. This deterministic ordering is an internal execution schedule; it does not change expression meaning or make declaration order semantically significant.

If not all `equ` nodes can be ordered, a directed cycle exists. The compiler follows unresolved dependency edges to locate a node that belongs to the cycle and reports `E_EQU_CYCLE` at that declaration's 1-based source line. For example, in `outside equ a+5`, `a equ b+1`, `b equ a+1`, the diagnostic points to `a` or `b`, not to `outside`. A self-reference such as `self equ self+1` is also `E_EQU_CYCLE`. An unknown name that has no declaration remains `E_UNDEFINED_SYMBOL`.

The graph only resolves `equ`-to-`equ` dependencies. The ordinary fixed-point layout still resolves label-address-dependent values, updates instruction sizes, and relaxes branches. The compiler therefore remains a flat-binary assembler with a layout phase, not an object linker. The symbol table and graph allow at most 2048 symbols and nodes; its adjacency matrix uses one bit per possible directed edge, and per-node counters/order data are kept in separate bounded tables.

The runtime capability contract advertises Kahn topological sorting, dependencies-first order, lowest-symbol-table-index tie-breaking and `E_EQU_CYCLE` in feature schema v16. These are observable compiler guarantees. Internal memory addresses and matrix layout are implementation details, not part of the language contract.

## Source diagnostics

Symbol names are limited to 63 bytes. The lexical token ceiling is 65 bytes so a maximum-length label plus its colon can be parsed before validating the name.

The compiler emits stable source-error codes: `E_SYNTAX` for malformed or unsupported source constructs; `E_RANGE` for integer literals outside the unsigned 64-bit range; `E_IDENTIFIER` for invalid or reserved symbol names; `E_DUPLICATE_SYMBOL` for repeated declarations; `E_UNDEFINED_SYMBOL` for unknown symbols; `E_EQU_CYCLE` for cyclic EQU definitions; `E_SYMBOL_LIMIT` when a declaration exceeds 1024 symbols; and `E_OUTPUT_LIMIT` when emitted output exceeds 65536 bytes. Input and output I/O failures use `E_INPUT` and `E_OUTPUT`. Source line and column values are 1-based; columns count source bytes.

## Instruction operation summaries

The following summaries describe the intended architectural operation; exact flag effects are those of the corresponding x86-64 instruction.

| Instruction | Operation |
|---|---|
| `MOV dst,src` | Copy the source value into the destination; flags are not modified. |
| `LEA dst,[base+index*scale+disp]` | Compute the effective address `base + index * scale + disp` and write it to the 64-bit destination; memory is not read. |
| `LEA dst,[disp32]` | Compute the sign-extended absolute address and write it to the 64-bit destination; memory is not read. |
| `ADD dst,src` | `dst := dst + src`. |
| `ADC dst,src` | `dst := dst + src + CF`. |
| `SUB dst,src` | `dst := dst - src`. |
| `SBB dst,src` | `dst := dst - src - CF`. |
| `AND dst,src` | `dst := dst AND src`. |
| `OR dst,src` | `dst := dst OR src`. |
| `XOR dst,src` | `dst := dst XOR src`. |
| `CMP a,b` | Set comparison flags as for `a - b`; do not store a result. |
| `TEST a,b` | Set logical-test flags as for `a AND b`; do not store a result. |
| `XCHG a,b` | Exchange the two register values. |
| `PUSH r64` | Decrement RSP by eight and store the 64-bit register value. |
| `PUSH r16` | Decrement RSP by two and store the low 16 bits; the instruction carries operand-size prefix `66`. |
| `PUSH [mem64]` | Decrement RSP by eight and store the qword read from the memory operand. |
| `PUSH imm8` / `PUSH imm32` | Push the signed immediate, sign-extended to the 64-bit stack-operation width by the processor. RUASM accepts only signed imm8 or signed imm32 encoding ranges. |
| `POP r64` | Load eight bytes from [RSP] into the 64-bit destination and increment RSP by eight. |
| `POP r16` | Load two bytes from [RSP] into the 16-bit destination and increment RSP by two; the instruction carries prefix `66`. |
| `POP [mem64]` | Load eight bytes from [RSP] into the qword memory operand and increment RSP by eight. |
| `INC dst` / `DEC dst` | Increment/decrement the destination by one; x86-64 flag behavior applies (CF is preserved). |
| `NOT dst` | Bitwise complement the destination; flags are not modified. |
| `NEG dst` | Replace destination with its two's-complement negation. |
| `SHL dst,count` | Shift the selected register destination left by the immediate or CL count. |
| `SHR dst,count` | Shift the selected register destination right logically. |
| `SAR dst,count` | Shift the selected register destination right arithmetically. |
| `ROL dst,count` / `ROR dst,count` | Rotate the selected register bits left or right. |
| `RCL dst,count` / `RCR dst,count` | Rotate the selected register bits through the carry flag. |
| `BSWAP dst` | Reverse four bytes for an r32 destination or eight bytes for an r64 destination. |
| `MOVZX dst,src` | Copy one source byte and zero-extend it to an r16/r32/r64 destination. |
| `MOVSX dst,src` | Copy one source byte and sign-extend it to an r16/r32/r64 destination. |
| `BT dst,index` | Copy the selected pre-operation bit into CF; do not modify the destination. |
| `BTS dst,index` | Copy the selected pre-operation bit into CF, then set that bit in the destination. |
| `BTR dst,index` | Copy the selected pre-operation bit into CF, then clear that bit in the destination. |
| `BTC dst,index` | Copy the selected pre-operation bit into CF, then invert that bit in the destination. |
| `NOP` | No architectural state change. |
| `RET` | Pop the return instruction pointer from the stack and transfer control to it. |
| `RET imm16` | Pop the return instruction pointer, then add the unsigned 16-bit immediate to RSP. |
| `SYSCALL` | Execute the processor's SYSCALL instruction; operating-system ABI behavior is outside the assembler language contract. |
| `IN AL/AX/EAX,port` | Read a byte/word/dword from the I/O port into the accumulator; the port is an imm8 immediate or DX. |
| `OUT port,AL/AX/EAX` | Write the accumulator byte/word/dword to the I/O port; the port is an imm8 immediate or DX. |
| `JMP target` | Transfer control unconditionally to the resolved direct target. |
| `JMP r64` / `JMP [mem64]` | Transfer control unconditionally to the address in the register or loaded from the qword memory operand. |
| `CALL r64` / `CALL [mem64]` | Push the return address, then transfer control to the address in the register or loaded from the qword memory operand. |
| `JE` / `JZ` | Transfer when ZF=1. |
| `JNE` / `JNZ` | Transfer when ZF=0. |
| `CALL target` | Push the return address and transfer control to the target. |

IN/OUT use the x86-64 port-I/O encodings. The assembler validates only the operand forms and immediate port range; it cannot establish whether the executing privilege level is allowed to access the selected port. A denied operation raises the processor-defined protection fault at runtime.

For `MOV r64, immediate`, RUASM uses the sign-extended `C7 /0 imm32` encoding when the value fits signed 32-bit range; otherwise it uses `B8+rd imm64`. RUASM checks accepted operand forms and encodes the instruction. It does not statically prove that a program obeys an OS ABI, stack discipline, calling convention, memory-safety rule or privilege requirement.

## Encoding and layout

RUASM's implemented integer instruction forms are listed in `RUASM-LANGUAGE-SPEC-0.39.md` and in the compiler's `--features=json`. Immediate and signed 32-bit displacement widths are validated by the relevant encoding handler. Indexed memory operands use SIB; the index register may not be RSP, scale is one of 1/2/4/8, and REX.X is emitted for R8–R15 index registers. An absolute memory operand uses ModR/M `mod=00`, `r/m=100` and the SIB byte `base=101`, `index=100`, followed by a 32-bit displacement that the processor sign-extends to 64 bits; it has no base or index register. Direct conditional and unconditional branch relaxation follows the fixed-point policy in the language specification. Indirect `JMP`/`CALL` register and memory forms are fixed-size and are not relaxed. The output is a flat byte sequence; RUASM does not create relocation records.


## Declarative fixed-opcode forms

For instruction records with `form_id=1`, the operand count is exactly zero. The validator accepts only end-of-line or a semicolon comment after the mnemonic. Any additional token or comma is an `E_SYNTAX` error and must not publish a new output. The opcode bytes are read from the same record that is reported through `--features=json`; there is no separate handler-local encoding for these forms.

The fixed-opcode table covers NOP (`90`), SYSCALL (`0F 05`) and the 30 additional fixed-opcode records. RET uses a specialized handler: no operand emits `C3`, and an `imm16` operand emits `C2 iw`. PUSH/POP register forms use the opcode-plus-register strategy (`50+rd` / `58+rd`) for r16/r64; PUSH/POP memory forms use the shared memory encoder with `FF /6` and `8F /0`; PUSH immediate uses a specialized handler. Indirect `JMP`/`CALL` register and memory forms use a specialized handler that emits `FF /4` or `FF /2` and reuses the shared memory encoder for the `[mem64]` operand. The complete `instructions.no_operand` inventory has 58 entries; `tests/fixed-opcodes-v1.asm` emits 85 exact bytes covering all 58, including implicit-operand string/conversion forms.


The current shift and rotate destination classes are restricted to `r64` and `r8`; the count is an immediate byte or `cl`. RUASM rejects other widths, memory destinations, non-CL count registers and immediate values outside `0..255`. Encoding follows the x86 Group-2 opcode extension for each mnemonic. The processor defines the effective count and flag behavior; programs should not assume that every status flag is defined for every count.


In RUASM 1.11.0, BSWAP accepts one r32 or r64 register. MOVZX and MOVSX accept r16/r32/r64 destinations and an r8-register or byte-memory source. The source width is always one byte and is fixed by the opcode. Immediate sources, wider register sources, byte destinations, memory destinations and high-byte aliases are rejected.


## Multiply and divide semantics

| Instruction | Architectural operation |
|---|---|
| `MUL r8` | Unsigned multiply AL by the operand; product is written to AX. |
| `MUL r16` | Unsigned multiply AX by the operand; product is written to DX:AX. |
| `MUL r32` | Unsigned multiply EAX by the operand; product is written to EDX:EAX. |
| `MUL r64` | Unsigned multiply RAX by the operand; product is written to RDX:RAX. |
| `IMUL r8` | Signed multiply AL by the operand; product is written to AX. |
| `IMUL r16` | Signed multiply AX by the operand; product is written to DX:AX. |
| `IMUL r32` | Signed multiply EAX by the operand; product is written to EDX:EAX. |
| `IMUL r64` | Signed multiply RAX by the operand; product is written to RDX:RAX. |
| `DIV r8` | Unsigned divide AX by the operand; quotient goes to AL and remainder to AH. |
| `DIV r16` | Unsigned divide DX:AX by the operand; quotient goes to AX and remainder to DX. |
| `DIV r32` | Unsigned divide EDX:EAX by the operand; quotient goes to EAX and remainder to EDX. |
| `DIV r64` | Unsigned divide RDX:RAX by the operand; quotient goes to RAX and remainder to RDX. |
| `IDIV r8` | Signed divide AX by the operand; quotient goes to AL and remainder to AH. |
| `IDIV r16` | Signed divide DX:AX by the operand; quotient goes to AX and remainder to DX. |
| `IDIV r32` | Signed divide EDX:EAX by the operand; quotient goes to EAX and remainder to EDX. |
| `IDIV r64` | Signed divide RDX:RAX by the operand; quotient goes to RAX and remainder to RDX. |

The processor defines the exact flag behavior and raises a divide exception for a zero divisor or a quotient that does not fit. RUASM does not perform static value-range analysis for these runtime conditions. The one-operand compiler forms accept exactly one GPR register operand at widths r8/r16/r32/r64. Memory, immediate and high-byte register operands are rejected by those forms. RUASM 1.12.9 adds a separate two-operand `IMUL dst,src` form and RUASM 1.12.10 adds a three-operand immediate form; these forms do not change one-operand `MUL`, `DIV` or `IDIV`.

Group-3 extension values are `/4` for MUL, `/5` for IMUL, `/6` for DIV and `/7` for IDIV. The 8-bit forms use opcode F6. The 16-bit forms use 66 F7, 32-bit forms use F7, and 64-bit forms use REX.W F7. R8–R15 additionally require REX.B at each width; the 16-bit operand-size prefix precedes REX. Invalid forms produce `E_SYNTAX` and do not replace a previously existing output file.


## Statement IR v1 boundary

Statement IR v1 caches source offsets, statement kind and ISA table metadata. Beta4 adds packed typed register nodes and source-span nodes for memory/immediate operands. Register nodes cache register class/index; span nodes still pass through the existing parsers. This is an implementation cache and does not redefine expression or operand semantics. No expression AST or typed memory-address decomposition is implemented.


## Typed operand IR v1 (Beta4)

Typed operand nodes are an internal cache and do not change language-level expression or instruction semantics. Every physical statement owns two 8-byte slots. A nonempty node encodes kind in byte 0, register index/reserved byte in byte 1, source token length in byte 2, 32-bit line-relative source offset in bytes 3–6, and zero in reserved byte 7.

Kinds 1 and 2 identify r64 and r8 registers and cache their architectural index. Kinds 3 and 4 identify memory and immediate-expression source spans. Register nodes bypass repeated register-name lookup; span nodes are copied back into the existing token buffer and parsed by the existing semantic parser. The compiler validates the same operand classes and emits the same bytes as Beta3 for the conformance corpus.

This cache is not an expression evaluator and does not replace layout, EQU dependency resolution or instruction-specific validation. The source bytes remain immutable for the duration of a compilation. `EQU` graph replay is still source-backed.


## Expression AST v1 implementation boundary

Beta5 constructs a 16-byte-node postorder AST for instruction immediates and memory displacements. The tree represents the already documented expression grammar and preserves its unsigned 64-bit bit-vector semantics: literal range checks, modulo-2^64 addition/subtraction/negation, checked shift counts, checked left-shift loss, and logical right shift remain unchanged. Symbols are looked up against the current symbol table whenever an AST is evaluated during layout; a cached AST never freezes a forward label's numeric value.

Memory operand IR caches base/index/scale fields and keeps the displacement expression in the AST. This does not expand the accepted addressing grammar. EQU and DB/DW/DD/DQ are deliberately still evaluated by the legacy expression path in Beta5; their behavior is unchanged. Source diagnostics retain statement/operand-level source positions; per-AST-node source spans are not yet part of this version.


## General-purpose register widths (Beta7)

The register names `rax`/`eax`/`ax` etc. identify width views of the same architectural GPR index. The register index is in `0..15`; the width is an independent property. Beta7 adds r32 and r16 names without changing the r64 indices used by earlier releases. The supported low-byte class contains `al`, `cl`, `dl`, `bl`, `spl`, `bpl`, `sil`, `dil` and `r8b` through `r15b`. These names use the architectural low-byte codes 0..15. `spl`, `bpl`, `sil` and `dil` require a REX prefix even when no extension bit is set; codes 8..15 set the applicable REX extension bit. High-byte registers `ah`, `ch`, `dh`, `bh` remain unsupported because any REX prefix selects the low-byte aliases instead.

For `mov`, `lea` and `xchg`, register-width selection is explicit and deterministic. MOV register/register operands must have the same width. XCHG register/register operands must have the same width. LEA accepts only a 64-, 32- or 16-bit destination and a memory-address expression whose base/index registers remain 64-bit. A mismatch or unsupported instruction-width combination is `E_SYNTAX`; no implicit widening, narrowing or register-class coercion is performed.

MOV r16 forms use operand-size prefix `66`; MOV r32 forms use the default 32-bit operand size; MOV r64 forms use `REX.W`. For extended register indices, the encoder emits REX.R/REX.B as required. LEA and XCHG follow the same operand-size and REX width rules. Prefix order is `66` before REX. The expected bytes are fixed by `tests/gpr-widths-v1.expected.bin` and checked on both host targets.

`mov r16,imm16` accepts unsigned values `0..65535` and sign-extended negative 16-bit values (the upper 48 bits all one and bit 15 one). `mov r32,imm32` accepts unsigned values `0..4294967295` and sign-extended negative 32-bit values (the upper 32 bits all one and bit 31 one). Values outside these representable forms return `E_RANGE`; immediate bits are not silently truncated. This is distinct from the `db/dw/dd/dq` data directives, which remain unsigned-only range checked. `mov r8,imm8` accepts unsigned values `0..255` and signed values `-128..-1`; the latter are emitted using their low-byte two's-complement representation. Values `-129` and `256` return `E_RANGE`. The data directives remain unsigned-only range checked.

The memory addressing model is unchanged: both base and index are r64. A 16-bit or 32-bit data operand selects the data width but does not select 16-bit or 32-bit effective-address calculation. Beta7 adds r16/r32 register-only ALU and TEST forms; it does not add r16/r32 memory forms. Stack, unary, shifts, rotates and multiply/divide now accept one register operand at widths r8/r16/r32/r64; BSWAP and MOVZX/MOVSX width forms are now listed explicitly in the v34 feature manifest.


## ALU and TEST width semantics (Beta7)

The Beta7 r16/r32 extension is limited to `ADD`, `ADC`, `SBB`, `SUB`, `AND`, `OR`, `XOR`, `CMP` and `TEST` with register-register and register-immediate forms. It does not add memory ALU or memory TEST forms at these widths.

All register-register forms require equal operand widths. The first operand is the destination. A mixed r16/r32/r64/r8 register pair is rejected as `E_SYNTAX`; the assembler does not insert conversions.

Integer expressions are evaluated using the existing 64-bit expression semantics. Before a width-specific immediate is encoded, the value must be representable either as an unsigned bit pattern in the selected width or as a negative signed value in that width. Values outside that range produce `E_RANGE`, and the output file is not replaced. For ALU operations, the encoder may choose the 8-bit sign-extended immediate opcode only when sign extension recreates the selected-width operand bit pattern. Otherwise the full 16- or 32-bit immediate encoding is used. `TEST` always uses its full-width immediate encoding.

A compact encoding is an implementation choice, not a semantic distinction. For every accepted source form, the selected encoding must produce the same architectural operand bit pattern as the full-width form.


## Declarative instruction metadata (Beta8)

The Beta8 ISA table stores descriptor bytes for the ALU and TEST families. These metadata do not alter the architectural behavior of the selected x86-64 instruction encodings. For ALU operations the pair is `(register/register opcode, ModR/M /digit)`; for TEST it is `(register/register opcode, immediate opcode)`. The encoder interprets each pair by its declared descriptor kind. The descriptor bytes are not emitted as a contiguous prefix.


## Conditional branch predicates (Beta9)

Jcc instructions do not alter flags. At execution time, the processor tests the flags produced by earlier instructions: JO = OF; JNO = not OF; JB = CF; JAE = not CF; JE/JZ = ZF; JNE/JNZ = not ZF; JBE = CF or ZF; JA = not CF and not ZF; JS = SF; JNS = not SF; JP = PF; JNP = not PF; JL = SF != OF; JGE = SF == OF; JLE = ZF or SF != OF; JG = not ZF and SF == OF. The assembler only encodes these predicates; it does not evaluate runtime flags.

Every conditional branch accepts a label target and is eligible for rel8/rel32 relaxation. The selected encoding is byte-for-byte equivalent in condition semantics. Direct `CALL label` remains a rel32-only transfer. Indirect `JMP`/`CALL` register and memory forms are fixed-size `FF /4` or `FF /2` encodings and do not participate in relaxation.


## Beta10 semantic boundary

Beta10 was metadata-only for Group-3: it published the opcode base and ModR/M `/digit` values without changing the then-accepted operand forms. RUASM 1.12.5 is a later functional extension: it adds the r16 and r32 register forms while preserving the existing r8 and r64 behavior. Every accepted instruction still takes exactly one explicit GPR source; the architectural accumulator/data registers are implicit. The architectural operations are listed in the table above.


## Unified Expression AST evaluation (Beta11)

Expression parsing produces the same AST node kinds and operator codes in instruction immediates, memory displacements, `EQU`, `DB`, `DW`, `DD` and `DQ`. The AST is immutable after construction.

For `EQU` and typed data expressions, the cache key is the absolute source-byte offset of the first expression byte. A cache entry stores the AST node range, not the computed value. On each evaluation, literal nodes retain their value, operator nodes combine their current children, and symbol nodes perform lookup against the current symbol table. This is required because label addresses and dependent `EQU` values can change while the layout algorithm converges.

The same source expression must therefore produce the same value only when its symbol environment is unchanged. Caching syntax does not imply memoizing evaluation. Invalid expressions, undefined symbols, cycles and range failures retain their existing diagnostics and output-publication rules.


## Version and AST contract

This document describes the language semantics in RUASM 1.10.1; the 1.10.1 correction does not change accepted source-language semantics. The unified AST behavior is additive at the implementation level and preserves the source-language semantics defined in the preceding revision.


### Nested expression depth and token boundary

Every recursive parenthesized expression owns a saved AST-builder operand-stack base and must return exactly one root node to its parent. The internal frame table has 4096 slots, but source expressions are each parsed as one lexical token and `source.max_token_bytes` is 65. Therefore the externally visible limit is the token boundary, not the internal frame-table capacity: a simple literal surrounded by 32 parenthesis pairs is accepted; 33 pairs exceed 65 bytes and return `E_SYNTAX` without publishing output.


## Declarative ISA registry semantics (Beta12)

The ISA registry has a fixed eight-byte record. Bytes 0..5 preserve the previous mnemonic/handler/form/descriptor layout; byte 6 selects an operand contract; byte 7 selects an encoding strategy. The IDs are descriptive, stable within ISA model v4, and are exposed in feature schema v21. Dispatch still uses the handler ID. The added fields do not by themselves authorize additional operand forms. JMP and CALL are the first branch handlers that consume their direct-branch opcode bytes from this registry. Direct JMP remains relaxable between rel8 and rel32; direct CALL remains rel32-only. The indirect JMP/CALL forms introduced in 1.12.8 are specialized handler forms and do not consume the direct-branch descriptor bytes. All previously supported source semantics and machine-code bytes are required to remain identical to Beta11.


## SETcc architectural semantics (RUASM 1.11.0)

A SETcc statement has one destination and no explicit source operand. At run time, the processor reads the relevant status flags and stores either the one-byte value `1` (predicate true) or `0` (predicate false). The operation leaves all flags unchanged. Its semantic predicate is identical to the same-suffix Jcc predicate: `o: OF`, `no: !OF`, `b: CF`, `ae: !CF`, `e: ZF`, `ne: !ZF`, `be: CF || ZF`, `a: !CF && !ZF`, `s: SF`, `ns: !SF`, `p: PF`, `np: !PF`, `l: SF != OF`, `ge: SF == OF`, `le: ZF || SF != OF`, `g: !ZF && SF == OF`. The `z` and `nz` spellings are aliases for `e` and `ne`.

The compiler accepts a low-byte GPR destination or an unqualified memory destination. The low-byte GPR code selects the ModR/M r/m field; extended registers select REX.B, while SPL/BPL/SIL/DIL force a REX prefix. Memory always has width one byte and uses ModR/M `/0`; effective-address REX.B/REX.X, SIB and displacement encoding follow the existing memory-operand rules. No operand-size prefix is emitted for SETcc.

These are machine-state semantics of the selected x86-64 instruction, not compile-time evaluation. RUASM does not prove that the preceding instruction established a meaningful flag value or that the destination is safe to write. Invalid operand classes fail during compilation before output publication.


## CMOVcc semantics

`CMOVcc dst,src` evaluates the condition suffix against the architectural status flags. If the condition is true, the source value is copied to the destination; otherwise the destination is unchanged. The instruction does not modify flags. The destination must be r16, r32 or r64. A register source must match its width; a memory source is read at the destination width. No immediate source or memory destination is permitted. The suffix-to-condition mapping is shared with Jcc/SETcc, including aliases `z` -> `e` and `nz` -> `ne`.


## BSWAP and byte-extension semantics (RUASM 1.11.0)

`BSWAP r32` reverses the four bytes in the destination and writes the resulting 32-bit value; the x86-64 architectural rule for a 32-bit GPR write clears the upper 32 bits. `BSWAP r64` reverses all eight bytes. Neither form reads or writes status flags. No memory form exists.

`MOVZX dst,src` interprets the source byte as an unsigned integer in `[0,255]` and stores its zero extension to the exact destination width. `MOVSX dst,src` interprets the source byte as a signed two's-complement integer in `[-128,127]` and stores its sign extension. A register source is exactly one of the low-byte aliases `al`/`cl`/`dl`/`bl`/`spl`/`bpl`/`sil`/`dil`/`r8b`–`r15b`. A memory source denotes one byte; no size keyword is required or accepted. The instruction itself determines its source width, while the destination GPR selects 16, 32 or 64 result bits. Flags are not modified.

Encoding uses `0F B6 /r` for MOVZX and `0F BE /r` for MOVSX. `66` selects an r16 destination, no operand-size prefix selects r32, and `REX.W` selects r64. In register form, REX.R extends the destination ModR/M.reg field and REX.B extends the source ModR/M.r/m field. The low-byte aliases `spl`, `bpl`, `sil`, `dil` require at least a bare REX prefix; extended aliases set REX.B. In memory form the shared address encoder supplies REX.B/REX.X and SIB/displacement bytes. RUASM must select the shortest legal displacement and omit a redundant REX prefix where possible.


## BT, BTS, BTR and BTC

RUASM accepts the exact forms listed by `instructions.bit_operations` in feature schema v39: matching-width register/register (`r16/r32/r64`), register/immediate-byte, and inferred-width memory/register. `BT` is read-only; `BTS`, `BTR` and `BTC` modify the selected destination bit. All four place the original selected bit in CF. Other arithmetic status flags are undefined by the x86 instruction semantics and must not be relied upon.

For a register destination, the processor uses the low bits of the bit index corresponding to the operand width. For a memory destination with a register index, x86 uses bit-string addressing: the signed bit index selects both the bit within the operand-sized element and an element offset from the supplied effective address. The compiler does not expand this into extra address arithmetic. Memory width is inferred from the same-width source register. Immediate memory forms and LOCK-prefixed forms are not accepted in RUASM 1.11.1.
The register/immediate encoding is `0F BA /4..7 ib`, with extension `/4` for BT, `/5` for BTS, `/6` for BTR and `/7` for BTC. Register/register and memory/register encodings are `0F A3` (BT), `0F AB` (BTS), `0F B3` (BTR) and `0F BB` (BTC), each with a ModR/M register operand. The operand-size and REX prefixes select the advertised 16-, 32- and 64-bit widths.


## Statement IR v4

Before source emission, RUASM classifies each physical source line into a 64-bit cache record. Bits 0..19 store the absolute byte offset, bits 20..27 store the statement kind, and bits 28..35 store the ISA table index. The encoding is lossless under the 1048575-byte input limit and the current 256-slot ISA-index range. A source containing no labels or EQU declarations can be emitted directly after classification; label/EQU sources retain the full symbol and branch-layout path. Unknown statements still reach the canonical parser and produce the same diagnostic.


## Generic expression-cache addressing (RUASM 1.11.1)

The generic AST root cache retains an 8-byte entry per expression start, keyed by the absolute source-byte offset. The internal address is `generic_expr_meta + (source_offset * 4)`. Distinct generic expression starts cannot be adjacent bytes: comma-separated data operands require at least a comma plus the next expression, and separate EQU/data statements are separated by statement text. Thus 8-byte cache entries do not overlap. The maximum source offset remains bounded by the 1048575-byte input limit and the reserved cache region. This is an internal storage optimization; AST node IDs, expression semantics and emitted bytes are unchanged.


## RUASM 1.12.3 stack register semantics

The supported register stack forms in 64-bit mode are `PUSH r16`, `PUSH r64`, `POP r16` and `POP r64`. A 16-bit push decrements RSP by 2 and stores two bytes; a 16-bit pop reads two bytes and increments RSP by 2. The default 64-bit forms transfer eight bytes. For `POP rsp`, the architectural POP ordering applies: the value read from the old stack top becomes the destination RSP. The assembler does not rewrite or widen the operand.

`PUSH imm8` and `PUSH imm32` both push a sign-extended immediate as defined by x86-64. RUASM accepts only values representable as signed imm8 or signed imm32; values outside signed imm32 range are rejected with `E_SYNTAX` by this implementation's form validator. (The generic integer-expression evaluator still evaluates 64-bit bit-vectors; this PUSH-specific restriction is applied at instruction validation.) `POP` has no immediate form. `PUSH/POP r32`, size-qualified memory forms, and other unadvertised operand classes are rejected with `E_SYNTAX`.

The exact r16 encoding pattern is `66 50+rd` for PUSH and `66 58+rd` for POP, with `REX.B` (`41`) inserted when `rd >= 8`. Exact byte order for all 16 register indices in both directions is frozen in `tests/isa-stack-r16.asm` and `tests/isa-stack-r16.expected.bin` (80 bytes).

## RUASM 1.12.7 stack memory semantics

RUASM 1.12.7 adds the qword memory stack forms `PUSH [mem64]` and `POP [mem64]`. `PUSH [mem64]` decrements RSP by eight and stores the qword read from the source address (`FF /6`). `POP [mem64]` loads eight bytes from the old stack top into the destination address and increments RSP by eight (`8F /0`). These are the standard x86-64 r/m64 stack encodings; the processor, not the assembler, validates that both the stack slot and the supplied address are mapped and writable.

The memory operand uses the same addressing model as the other memory families: `[base+index*scale+disp32]`, the RSP/RBP special encodings, extended base/index registers and the absolute `[disp32]` form with a signed 32-bit displacement. The width is fixed at 64 bits, so no size qualifier is accepted and no operand-size prefix is emitted. Combining a size keyword with the bracket expression, adding an immediate to `POP`, using an r32/r16 base register, an invalid scale, or a displacement outside signed 32-bit range is rejected with a stable `E_*` diagnostic and does not replace an existing output file.

The exact stack memory encoding pattern is frozen in `tests/stack-memory-v1.asm` and `tests/stack-memory-v1.expected.bin` (136 bytes), covering base, extended base, RSP/RBP special cases, disp8/disp32 boundaries, index and scale, extended index and absolute `[disp32]`. A GNU `as` oracle script, `tests/oracles/verify-stack-memory-v1.sh`, independently reproduces the same bytes where `as`/`objcopy` are available.

## RUASM 1.12.3 implicit-operand instruction semantics

The following instructions have no explicit source operands, but do read or write architectural state. A single execution performs one operation/one string element; no repeat prefix is implied.

| Mnemonic | Encoding | Implicit state and architectural effect |
|---|---|---|
| `NOP` | `90` | No architectural state change. |
| `RET` | `C3` | Pops the near return instruction pointer from the stack and transfers control. |
| `RET imm16` | `C2 iw` | Pops the near return instruction pointer, then adds the unsigned 16-bit immediate to RSP. |
| `SYSCALL` | `0F 05` | Performs the processor syscall transition; OS ABI and syscall-number conventions are outside the assembler contract. |
| `CLC` / `STC` / `CMC` | `F8` / `F9` / `F5` | Clear, set or complement CF. |
| `CLD` / `STD` | `FC` / `FD` | Clear or set DF; this controls the direction of string-index updates. |
| `CLI` / `STI` | `FA` / `FB` | Clear or set IF; execution may fault when privilege rules prohibit the operation. |
| `HLT` | `F4` | Halts instruction execution until an enabled event; privilege and interrupt state apply. |
| `INT3` / `INT1` | `CC` / `F1` | Raise the architectural breakpoint/debug exception. |
| `LEAVE` | `C9` | Sets RSP from RBP, then pops the saved frame pointer into RBP (default 64-bit operation). |
| `RETF` | `CB` | Performs a far return; selector/privilege semantics are defined by the processor and current execution mode. |
| `PUSHFQ` / `POPFQ` | `9C` / `9D` | Push or restore RFLAGS subject to the processor's writable/reserved-bit and privilege rules. |
| `SAHF` / `LAHF` | `9E` / `9F` | Transfer the architecturally defined status subset between AH and flags. |
| `CDQE` | `48 98` | Sign-extends EAX into RAX. |
| `CQO` | `48 99` | Sign-extends RAX into RDX:RAX. |
| `CBW` / `CWDE` / `CWD` | `66 98` / `98` / `66 99` | Sign-extend AL→AX, AX→EAX, or AX→DX:AX respectively. |
| `CPUID` | `0F A2` | Reads EAX/ECX leaf/subleaf selectors and returns CPU identification data in EAX/EBX/ECX/EDX. |
| `RDTSC` | `0F 31` | Reads the timestamp counter into EDX:EAX; serialization is not implied. |
| `RDMSR` / `WRMSR` | `0F 32` / `0F 30` | Read or write a model-specific register selected by ECX, using EDX:EAX; privilege and MSR validity rules apply. |
| `RDPMC` | `0F 33` | Reads the performance-monitoring counter selected by ECX into EDX:EAX; privilege/configuration rules apply. |
| `UD2` | `0F 0B` | Deliberately raises the invalid-opcode exception. |
| `EMMS` | `0F 77` | Marks MMX state available to x87 (clears the MMX tag state); it does not restore prior x87 register contents. |
| `SYSENTER` / `SYSEXIT` | `0F 34` / `0F 35` | Perform fast system-entry/exit transitions using model-specific system state; OS setup is outside the assembler contract. |
| `CLTS` | `0F 06` | Clears CR0.TS; privileged. |
| `INVD` / `WBINVD` | `0F 08` / `0F 09` | Invalidate caches, or write back and invalidate caches; privileged and platform effects apply. |
| `XLATB` | `D7` | Loads AL from the byte at the effective address based on RBX plus zero-extended AL (segment semantics remain architectural). |
| `MOVSB` / `MOVSW` / `MOVSD` / `MOVSQ` | `A4` / `66 A5` / `A5` / `48 A5` | Copies one 1/2/4/8-byte element from [RSI] to [RDI]; advances or retreats RSI and RDI by the element size according to DF. |
| `CMPSB` / `CMPSW` / `CMPSD` / `CMPSQ` | `A6` / `66 A7` / `A7` / `48 A7` | Compares one source element at [RSI] with one destination element at [RDI], updates flags, and adjusts RSI/RDI according to DF. |
| `SCASB` / `SCASW` / `SCASD` / `SCASQ` | `AE` / `66 AF` / `AF` / `48 AF` | Compares AL/AX/EAX/RAX with one element at [RDI], updates flags, and adjusts RDI according to DF. |
| `STOSB` / `STOSW` / `STOSD` / `STOSQ` | `AA` / `66 AB` / `AB` / `48 AB` | Stores AL/AX/EAX/RAX to [RDI] and adjusts RDI according to DF. |
| `LODSB` / `LODSW` / `LODSD` / `LODSQ` | `AC` / `66 AD` / `AD` / `48 AD` | Loads one element from [RSI] into AL/AX/EAX/RAX and adjusts RSI according to DF. |
| `WAIT` | `9B` | Waits for pending x87 floating-point exceptions according to processor behavior. |

For the string instructions, DF=0 advances the index register by the element size and DF=1 decrements it. A single instruction does not repeat. `REP`, `REPE` and `REPNE` are not accepted as prefixes or standalone mnemonics. The mnemonic `MOVSD` here is the string move-dword instruction; scalar SSE `MOVSD` is not implemented. Similarly, no SSE/MMX/x87 instruction family is implied by these names.

The string instructions can access memory and therefore can fault on invalid or non-canonical addresses, segment constraints, or page permissions. The assembler checks only syntax and encoding; it does not prove memory validity, privilege, CPU feature availability, or OS configuration.


## RUASM 1.12.3 RET imm16 semantics

`RET` with no operand pops the 8-byte near return instruction pointer from the stack and transfers control to it (`C3`). `RET imm16` pops the return instruction pointer and then adds the unsigned 16-bit immediate to RSP (`C2 iw`); the architectural x86-64 behaviour applies unchanged, including the addition happening after the return-address pop.

The emitted immediate is the evaluated expression reduced to exactly two little-endian bytes: `C2`, then the low byte, then the high byte. The accepted range is `0..65535`; anything outside it is `E_RANGE` and no output is published. RUASM adds no alternative virtual-machine interpretation of the instruction.


## RUASM 1.12.3 Group-3 width semantics

For 16-bit operations, the implicit accumulator is AX and the double-width product/dividend is DX:AX. For 32-bit operations, the implicit accumulator is EAX and the double-width product/dividend is EDX:EAX. For 64-bit operations, these are RAX and RDX:RAX. The byte forms use AL and AX. The processor determines flags and raises the architectural divide exception for zero divisors or quotient overflow. The assembler does not evaluate these runtime conditions.


## RUASM 1.12.5 absolute memory semantics

The absolute memory operand `[disp32]` denotes the 64-bit effective address obtained by sign-extending its signed 32-bit displacement. It has no base register and no index register. The encoded displacement is the evaluated expression reduced to exactly four little-endian bytes, regardless of how small the value is; RUASM does not apply disp8 relaxation to this form.

The accepted displacement range is `-2147483648..2147483647`. A value outside that range is `E_RANGE` and no output file is published or replaced. Positive literals above `2147483647`, including `0x80000000` and `0xFFFFFFFF`, are rejected rather than reinterpreted as negative displacements. Combining an absolute displacement with an index or scale is outside the form and is rejected; a base register must be written explicitly when indexed addressing is intended.

For `MOV`, the data width and read/write direction are determined by the register operand exactly as for base/index memory operands. `LEA` computes the sign-extended address without reading memory. ALU, TEST, BT/BTS/BTR/BTC, SETcc and CMOVcc use the same addressing bytes in their existing memory operand positions; the architectural instruction semantics and flag effects are unchanged. The processor, not the assembler, validates whether the resulting address is mapped and accessible at run time.

## RUASM 1.12.5 mov r64,immediate width semantics

`MOV` with a 64-bit destination and an immediate operand accepts `-2147483648..2147483647` as the seven-byte sign-extended form (`REX.W C7 /0 imm32`) and `2147483648..0xFFFFFFFFFFFFFFFF` as the ten-byte movabs form (`REX.W B8+rd imm64`). Values below `-2147483648` are treated as unsigned 64-bit literals when they fit in `0..0xFFFFFFFFFFFFFFFF` and therefore encode as movabs; the encoder never wraps, truncates or sign-truncates a literal to force the shorter form. A literal outside the unsigned 64-bit range is `E_RANGE` and no output file is published or replaced. `r8`, `r16` and `r32` destinations keep their own width rules: `0..255`/`-128..-1` for `r8`, `0..65535` for `r16`, `0..4294967295` for `r32`. Exact bytes are pinned by `tests/64-bit-immediate-r64-v1.asm` and `tests/64-bit-immediate-r64-v1.expected.bin` (125 bytes, GNU `as --64` oracle).

## RUASM 1.12.8 indirect branch semantics

`JMP r64` transfers control to the 64-bit address in the source register. `JMP [mem64]` loads a 64-bit target address from the effective address and transfers control to it. Neither form changes RSP or the status flags.

`CALL r64` and `CALL [mem64]` compute the return address (the address of the instruction following the complete indirect call encoding), decrement RSP by eight, store the return address at the new stack top, and transfer control to the target. The target is the register value or the 64-bit value loaded from memory. The status flags are not modified.

The indirect forms use the same memory addressing model as the other memory families: base+index*scale+disp32, with an optional index and scale, and the absolute `[disp32]` form. The operand width is fixed at 64 bits; no size qualifier is accepted. The processor, not the assembler, validates whether the target address and stack slot are mapped and executable/writable at run time.

`r32`, `r16` and `r8` register operands, far/segment transfers, size-qualified memory operands, extra operands, malformed brackets, invalid scales and out-of-range displacements are rejected with `E_SYNTAX` or `E_RANGE` and do not publish or replace output. Exact bytes are pinned by `tests/indirect-branch-v1.asm` and `tests/indirect-branch-v1.expected.bin` (234 bytes, 70 forms); `tests/oracles/verify-indirect-branch-v1.sh` independently reproduces the golden bytes with GNU `as`/`objcopy` where available.

## RUASM 1.12.9 two-operand IMUL semantics

`IMUL dst, src` multiplies the signed values in the destination register and the source operand, then stores the low half of the product in the destination register. The destination is r16, r32 or r64 and determines the operation width. A register source must have the same width; a memory source is read at the destination width. The full-width signed product is formed internally and its high half is discarded; CF and OF are set when the discarded half is not merely the sign extension of the stored half, following x86-64 semantics. The other status flags are undefined by the instruction.

This two-operand form is distinct from one-operand `IMUL`, which multiplies the implicit accumulator and writes the double-width product to AX, DX:AX, EDX:EAX or RDX:RAX. `IMUL r8, r8`, mismatched register widths, a memory destination, an immediate source and a third operand are not accepted; they fail with `E_SYNTAX` and do not publish or replace output. An out-of-range memory displacement fails with `E_RANGE`.

Encoding is `0F AF /r` with the destination in the ModR/M `reg` field and the register or memory source in `r/m`. The 16-bit form carries `66` before any REX byte, the 32-bit form uses the default operand size, and the 64-bit form carries `REX.W`. Extended destination and base registers set REX.R/REX.B, extended index registers set REX.X, and the shared memory encoder supplies SIB and displacement bytes. Exact bytes are pinned by `tests/imul-operands-v1.asm` and `tests/imul-operands-v1.expected.bin` (191 bytes, 34 forms); `tests/oracles/verify-imul-operands-v1.sh` independently reproduces the golden bytes with GNU `as`/`objcopy` where available.


## RUASM 1.12.10 three-operand IMUL immediate semantics

`IMUL dst, src, imm` multiplies the signed value of the register or memory source by the signed immediate value and stores the low destination-width bits in `dst`. The destination is r16, r32 or r64. A register source must have the same width; memory width is inferred from the destination. The immediate is sign-extended when encoded with the short form. CF and OF are set when the mathematical product does not fit the signed destination width; SF, ZF, AF and PF are undefined by the instruction.

The encoder prefers opcode `6B /r ib` when the immediate value is representable by sign-extended imm8 at the destination width. Otherwise it emits `69 /r iw` for r16 or `69 /r id` for r32/r64. For r64, the full immediate must fit signed 32-bit range. For r16/r32, the value must fit the existing corresponding-width immediate bit-pattern policy. Immediate bytes are little-endian. The destination occupies ModR/M `reg`; the source register/memory operand occupies `r/m`. Prefix rules are `66` for r16, default operand size for r32, and `REX.W` for r64; extended destination/source/base/index registers use the shared REX and memory encoding rules.

The form does not mean `dst = dst * src * imm`: the prior contents of `dst` are not a multiplicand. The two-operand `IMUL dst,src` remains a separate `0F AF /r` operation. The non-standard two-operand spelling `imul rax,5`, r8, mismatched register widths, memory destination, non-immediate third operand, fourth operand and out-of-range immediates are rejected with `E_SYNTAX` or `E_RANGE`. A failed assembly does not publish or replace output. Exact bytes are pinned by the 82-byte, 15-form `tests/imul-immediate-v1.asm`; RUASM, FASM 1.73.35 and GNU `as --64`/`objcopy` produce identical bytes for this fixture.
