#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
compiler=./bin/linux-x86_64/ruasm
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
"$compiler" --version=json > "$tmp/version.json"
"$compiler" --features=json > "$tmp/features.json"
cmp "$tmp/features.json" spec/contracts/ruasm-features-v39.example.json
grep -F '"version":"1.12.10"' "$tmp/version.json" >/dev/null
grep -F '"schema_version":39' "$tmp/features.json" >/dev/null
for source in examples/*.asm tests/fixed-opcodes-v1.asm tests/isa-stack-r16.asm tests/imul-operands-v1.asm tests/imul-immediate-v1.asm; do
  "$compiler" "$source" --check --diagnostics=json
  out="$tmp/$(basename "$source").bin"
  "$compiler" "$source" -o "$out" --quiet
  case "$source" in
    tests/fixed-opcodes-v1.asm) cmp "$out" tests/fixed-opcodes-v1.expected.bin ;;
    tests/isa-stack-r16.asm) cmp "$out" tests/isa-stack-r16.expected.bin ;;
    tests/imul-operands-v1.asm) cmp "$out" tests/imul-operands-v1.expected.bin ;;
    tests/imul-immediate-v1.asm) cmp "$out" tests/imul-immediate-v1.expected.bin ;;
  esac
done
sha256sum -c SHA256SUMS
echo 'PASS: public package examples, exact-byte fixtures and checksums'
