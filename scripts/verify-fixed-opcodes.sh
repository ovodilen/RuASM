#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
COMPILER=./bin/linux-x86_64/ruasm
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
"$COMPILER" tests/fixed-opcodes-v1.asm -o "$TMP/fixed-opcodes.bin" --quiet
cmp tests/fixed-opcodes-v1.expected.bin "$TMP/fixed-opcodes.bin"
echo 'PASS: zero-operand fixed-opcode encodings (44 bytes)'