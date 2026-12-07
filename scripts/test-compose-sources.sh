#!/bin/sh
# Exercise --check against stale generated files without touching the checkout.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

mkdir -p "$tmp/tools" "$tmp/src/core" "$tmp/src/platform" "$tmp/src/generated"
cp tools/compose-sources.sh "$tmp/tools/"
cp src/core/ruasm-core.asm "$tmp/src/core/"
cp -R src/platform/linux src/platform/windows "$tmp/src/platform/"
cp -R src/generated/linux src/generated/windows "$tmp/src/generated/"

(
  cd "$tmp"
  ./tools/compose-sources.sh --check
)
echo 'PASS: clean generated sources are accepted'

check_stale_is_read_only() {
  relative=$1
  name=$(basename "$relative")
  backup="$tmp/original-$name"
  expected="$tmp/stale-$name"
  cp "$tmp/$relative" "$backup"
  printf '\n; stale fixture\n' >> "$tmp/$relative"
  cp "$tmp/$relative" "$expected"

  if (cd "$tmp" && ./tools/compose-sources.sh --check >"$tmp/check.stdout" 2>"$tmp/check.stderr"); then
    echo "FAIL: --check accepted stale generated source: $relative" >&2
    exit 1
  fi

  if ! cmp -s "$tmp/$relative" "$expected"; then
    echo "FAIL: --check modified stale generated source: $relative" >&2
    exit 1
  fi

  if ! grep -F "ERROR: generated source is stale: $relative" "$tmp/check.stderr" >/dev/null; then
    echo "FAIL: --check did not report the stale generated source: $relative" >&2
    exit 1
  fi

  mv "$backup" "$tmp/$relative"
  echo "PASS: stale $relative is rejected without modifying it"
}

check_stale_is_read_only src/generated/linux/ruasm.asm
check_stale_is_read_only src/generated/windows/ruasm-windows.asm
