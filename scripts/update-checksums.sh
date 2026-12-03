#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT HUP INT TERM
find . -type f ! -path './.git/*' ! -path './SHA256SUMS' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum > "$tmp"
awk '{ h=$1; $1=""; sub(/^  /, "  "); print h $0 }' "$tmp" > SHA256SUMS
echo "PASS: wrote $(wc -l < SHA256SUMS) checksums"
