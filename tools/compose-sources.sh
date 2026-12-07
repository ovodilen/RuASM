#!/bin/sh
# Compose complete Linux and Windows translation units from one shared core.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
CHECK_ONLY=0
case "$#" in
  0) ;;
  1)
    [ "$1" = "--check" ] || { echo "usage: $0 [--check]" >&2; exit 2; }
    CHECK_ONLY=1
    ;;
  *) echo "usage: $0 [--check]" >&2; exit 2 ;;
esac
compose() {
  prefix=$1 suffix=$2 output=$3
  tmp="$output.compose.tmp"
  cat "$prefix" src/core/ruasm-core.asm "$suffix" > "$tmp"
  awk '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    function hexvalue(s, i, d, n, c) {
      sub(/^0[xX]/, "", s); n=0
      for (i=1; i<=length(s); i++) { c=tolower(substr(s,i,1)); d=index("0123456789abcdef",c)-1; if (d<0) return -1; n=n*16+d }
      return n
    }
    {
      line=$0; sub(/[ \t]*;.*/, "", line)
      if (line !~ /^[ \t]*$/) {
        sub(/^[ \t]+/, "", line); gsub(/[ \t]+/, " ", line); gsub(/[ \t]*,[ \t]*/, ",", line)
        if (line ~ /^db /) {
          rest=substr(line,4); count=split(rest, part, ","); converted="db "; ok=1
          for (i=1; i<=count; i++) {
            t=trim(part[i]); if (t ~ /^0[xX][0-9a-fA-F]+$/) v=hexvalue(t); else if (t ~ /^[0-9]+$/) v=t+0; else {ok=0; break}
            if (v<0 || v>255) {ok=0; break}; if (i>1) converted=converted ","; converted=converted sprintf("%d",v)
          }
          if (ok) line=converted
        }
        print line
      }
    }
  ' "$tmp" > "$tmp.compact"
  awk '
    function flush_db() { if (pending != "") print "db " pending; pending="" }
    /^db [0-9][0-9,]*$/ { body=substr($0,4); if (pending=="") pending=body; else if (length(pending)+1+length(body)<=3800) pending=pending "," body; else {flush_db(); pending=body}; next }
    {flush_db(); print}
    END {flush_db()}
  ' "$tmp.compact" > "$tmp.merged"
  mv -f "$tmp.merged" "$tmp"
  rm -f "$tmp.compact"
  if [ "$CHECK_ONLY" -eq 1 ]; then
    if ! cmp -s "$tmp" "$output"; then
      echo "ERROR: generated source is stale: $output" >&2
      rm -f "$tmp"
      return 1
    fi
    rm -f "$tmp"
  else
    mv -f "$tmp" "$output"
  fi
}
compose src/platform/linux/ruasm-prefix.asm src/platform/linux/ruasm-suffix.asm src/generated/linux/ruasm.asm
compose src/platform/windows/ruasm-prefix.asm src/platform/windows/ruasm-suffix.asm src/generated/windows/ruasm-windows.asm
if [ "$CHECK_ONLY" -eq 1 ]; then
  printf 'PASS: public Linux and Windows generated sources match shared core and platform fragments\n'
else
  printf 'PASS: public Linux and Windows generated sources composed from shared core\n'
fi
