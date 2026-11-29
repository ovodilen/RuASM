#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
COMPILER=./bin/linux-x86_64/ruasm
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

"$COMPILER" --version=json > "$TMP/version.json"
"$COMPILER" --features=json > "$TMP/features.json"
python3 - "$TMP/version.json" "$TMP/features.json" <<'PY'
import json, sys
version = json.load(open(sys.argv[1], encoding="utf-8"))
features = json.load(open(sys.argv[2], encoding="utf-8"))
assert version["name"] == "RUASM" and version["version"] == "1.11.5"
assert version["target"] == "x86_64" and version["self_hosted"] is True
assert features["schema_version"] == 30
assert len([m for m in features["mnemonics"] if m not in {"db", "dw", "dd", "dq"}]) == 125
assert len(features["isa_model"]["declarative_forms"]) == 68
assert features["source"]["max_bytes"] == 1048575
assert features["output"]["max_bytes"] == 4194304
assert features["intermediate_representation"]["version"] == 4
assert features["intermediate_representation"]["record_bytes"] == 8
assert features["intermediate_representation"]["record_fields"] == ["source_offset_u20", "kind_u8", "isa_index_u8"]
fixed = {"clc", "stc", "cmc", "cld", "std", "cli", "sti", "hlt", "int1", "int3", "leave", "retf", "pushfq", "popfq", "sahf", "lahf", "cdqe", "cqo", "cpuid", "rdtsc", "rdmsr", "wrmsr", "rdpmc", "ud2", "emms", "sysenter", "sysexit", "clts", "invd", "wbinvd"}
assert fixed.issubset({str(m).lower() for m in features["instructions"]["no_operand"]})
print("PASS: RUASM 1.11.5 schema v30, 125 mnemonics, 68 ISA forms, IR v4 and 30 fixed opcodes")
PY

for source in examples/*.asm; do
  "$COMPILER" "$source" --check --diagnostics=json
  output="$TMP/$(basename "$source").bin"
  "$COMPILER" "$source" -o "$output" --quiet
  test -s "$output"
done

echo 'PASS: all example sources validate and compile'

"$COMPILER" tests/fixed-opcodes-v1.asm -o "$TMP/fixed-opcodes.bin" --quiet
cmp tests/fixed-opcodes-v1.expected.bin "$TMP/fixed-opcodes.bin"
echo 'PASS: 30 fixed opcodes match the 44-byte exact-byte fixture'

if [ -f SHA256SUMS ]; then sha256sum -c SHA256SUMS; fi