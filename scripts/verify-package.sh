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
# Verify that the checksum manifest covers every public file, not just
# the subset of entries it happens to contain.
find . -type f ! -path './.git/*' ! -path './SHA256SUMS' -print |
  LC_ALL=C sort > "$tmp/files.expected"
awk 'NF >= 2 { print $2 }' SHA256SUMS |
  LC_ALL=C sort > "$tmp/files.listed"
if ! diff -u "$tmp/files.expected" "$tmp/files.listed"; then
  echo 'FAIL: SHA256SUMS does not exactly cover the public package' >&2
  exit 1
fi

# Keep the release metadata and the compiler's self-reported version aligned.
printf 'RUASM SOVEREIGN SYSTEMS TOOLCHAIN 1.12.10\\n' |
  cmp - VERSION.txt
grep -F '"version": "1.12.10"' RELEASE-MANIFEST-1.12.10.json >/dev/null

# Discover fixtures instead of maintaining a second, manually curated list.
for source in examples/*.asm tests/*.asm; do
  [ -f "$source" ] || continue
  "$compiler" "$source" --check --diagnostics=json
  out="$tmp/$(printf '%s' "$source" | tr '/' '_').bin"
  "$compiler" "$source" -o "$out" --quiet
  case "$source" in
    tests/*.asm)
      expected="${source%.asm}.expected.bin"
      if [ ! -f "$expected" ]; then
        echo "FAIL: missing exact-byte fixture: $expected" >&2
        exit 1
      fi
      cmp "$out" "$expected"
      ;;
  esac
done
sha256sum -c SHA256SUMS
echo 'PASS: package inventory, release metadata, all examples, discovered exact-byte fixtures and checksums'
