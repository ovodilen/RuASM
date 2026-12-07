#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT HUP INT TERM
./bin/linux-x86_64/ruasm src/generated/windows/ruasm-windows.asm -o "$tmp" --quiet
cmp "$tmp" bin/windows-x86_64/ruasm.exe
echo 'PASS: Windows PE cross-build is byte-identical'
