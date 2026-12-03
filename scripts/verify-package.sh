#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
compiler=./bin/linux-x86_64/ruasm
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
"$compiler" --version=json > "$tmp/version.json"
"$compiler" --features=json > "$tmp/features.json"
cmp "$tmp/features.json" spec/contracts/ruasm-features-v35.example.json
python3 - "$tmp/version.json" "$tmp/features.json" <<'PY'
import json, sys
version = json.load(open(sys.argv[1], encoding="utf-8"))
features = json.load(open(sys.argv[2], encoding="utf-8"))
assert version["name"] == "RUASM" and version["version"] == "1.12.6"
assert version["host"] == "linux-x86_64" and version["target"] == "x86_64"
assert features["schema_version"] == 35
assert len([m for m in features["mnemonics"] if m not in {"db", "dw", "dd", "dq"}]) == 150
assert len(features["isa_model"]["declarative_forms"]) == 93
assert features["source"]["max_bytes"] == 1048575
assert features["output"]["max_bytes"] == 4194304
assert features["intermediate_representation"]["version"] == 4
print("PASS: live RUASM 1.12.6 / feature schema v35 contract")
PY
for source in examples/*.asm; do
  "$compiler" "$source" --check --diagnostics=json
  out="$tmp/$(basename "$source").bin"
  "$compiler" "$source" -o "$out" --quiet
  test -s "$out"
done
"$compiler" tests/fixed-opcodes-v1.asm -o "$tmp/fixed.bin" --quiet
cmp "$tmp/fixed.bin" tests/fixed-opcodes-v1.expected.bin
"$compiler" tests/isa-stack-r16.asm -o "$tmp/stack-r16.bin" --quiet
cmp "$tmp/stack-r16.bin" tests/isa-stack-r16.expected.bin
sha256sum -c SHA256SUMS
echo 'PASS: public package examples, exact-byte fixtures and checksums'
