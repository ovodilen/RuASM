#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
sh ./scripts/test-compose-sources.sh
./tools/compose-sources.sh --check
compiler=${RUASM_COMPILER:-./bin/linux-x86_64/ruasm}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
"$compiler" --version=json > "$tmp/version.json"
"$compiler" --features=json > "$tmp/features.json"
cmp "$tmp/features.json" spec/contracts/ruasm-features-v40.example.json
grep -F '"version":"1.12.10"' "$tmp/version.json" >/dev/null
grep -F '"schema_version":40' "$tmp/features.json" >/dev/null
for feature in '"stack_memory"' '"indirect_branches"' '"imul_operands"' '"imul_immediate"' '"io"' '"IN r8,imm8"'; do
  grep -F "$feature" "$tmp/features.json" >/dev/null
done
grep -F 'jmp r64' docs/AI-VIBECODING-GUIDE.md >/dev/null
grep -F 'three-operand immediate form' docs/AI-VIBECODING-GUIDE.md >/dev/null
for source in examples/*.asm tests/fixed-opcodes-v1.asm tests/isa-stack-r16.asm tests/stack-memory-v1.asm tests/indirect-branch-v1.asm tests/imul-operands-v1.asm tests/imul-immediate-v1.asm tests/io-ports-v1.asm; do
  "$compiler" "$source" --check --diagnostics=json
  out="$tmp/$(basename "$source").bin"
  "$compiler" "$source" -o "$out" --quiet
  case "$source" in
    tests/fixed-opcodes-v1.asm) cmp "$out" tests/fixed-opcodes-v1.expected.bin ;;
    tests/isa-stack-r16.asm) cmp "$out" tests/isa-stack-r16.expected.bin ;;
    tests/stack-memory-v1.asm) cmp "$out" tests/stack-memory-v1.expected.bin ;;
    tests/indirect-branch-v1.asm) cmp "$out" tests/indirect-branch-v1.expected.bin ;;
    tests/imul-operands-v1.asm) cmp "$out" tests/imul-operands-v1.expected.bin ;;
    tests/imul-immediate-v1.asm) cmp "$out" tests/imul-immediate-v1.expected.bin ;;
    tests/io-ports-v1.asm) actual=$(od -An -v -tx1 "$out" | tr -d ' \n'); expected=$(tr -d ' \n' < tests/io-ports-v1.expected.hex); [ "$actual" = "$expected" ] || { echo 'FAIL: IN/OUT exact-byte fixture mismatch' >&2; exit 1; } ;;
  esac
done
while IFS= read -r form; do
  [ -n "$form" ] || continue
  printf '%s\\n' "$form" > "$tmp/io-invalid.asm"
  printf 'KEEP' > "$tmp/io-keep.bin"
  if "$compiler" "$tmp/io-invalid.asm" -o "$tmp/io-keep.bin" --quiet >/dev/null 2>&1; then
    echo "FAIL: invalid IN/OUT form was accepted: $form" >&2
    exit 1
  fi
  printf 'KEEP' > "$tmp/io-keep.expected"
  cmp "$tmp/io-keep.expected" "$tmp/io-keep.bin"
done <<'IO_INVALID_FORMS'
in rax,dx
in r8b,dx
in al,ax
in al,[rbx]
in al,256
in al,-1
out dx,rax
out dx,r8b
out al,dx
out 256,al
out [rbx],al
IO_INVALID_FORMS
echo 'PASS: IN/OUT invalid forms are rejected atomically'
sha256sum -c SHA256SUMS
echo 'PASS: public package examples, exact-byte fixtures and checksums'
