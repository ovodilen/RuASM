#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
compiler=./bin/linux-x86_64/ruasm
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT HUP INT TERM
"$compiler" src/generated/windows/ruasm-windows.asm -o "$tmp" --quiet
cmp "$tmp" bin/windows-x86_64/ruasm.exe
echo 'PASS: Windows PE cross-source rebuild is byte-identical'
