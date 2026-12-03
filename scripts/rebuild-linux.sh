#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
compiler=./bin/linux-x86_64/ruasm
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT HUP INT TERM
"$compiler" src/generated/linux/ruasm.asm -o "$tmp" --quiet
cmp "$tmp" bin/linux-x86_64/ruasm
echo 'PASS: Linux compiler rebuild is byte-identical'
