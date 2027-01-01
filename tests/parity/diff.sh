#!/bin/sh
# diff -rq of the Go and Rust output trees (one <input>.res per input); on a difference, the first
# differing files, each with the record headers ("<op> <kind> <len>") that differ and the first
# differing byte: tests/parity/diff.sh <go-out> <rust-out>
# The files in known-differences.txt beside this script may differ.
set -u
diff -rq "$1" "$2" >/tmp/all.txt
[ $? -le 1 ] || exit 2
awk 'NR == FNR { if (!/^#/) known[$1]; next }
  { name = $2; sub(/.*\//, "", name) }
  !(/^Files .* differ$/ && name in known)' "$(dirname "$0")/known-differences.txt" /tmp/all.txt >/tmp/diff.txt || exit 2
[ -s /tmp/diff.txt ] || exit 0
wc -l </tmp/diff.txt
head -20 /tmp/diff.txt
echo "first differences:"
sed -n -E 's/^Files (.*) and .* differ$/\1/p' /tmp/diff.txt | head -12 | while read -r g; do
  f=${g#$1/}
  echo "--- $f"
  grep -a -E '^[a-z]+ (out|err|partial) [0-9]+$' "$1/$f" >/tmp/go.hdr
  grep -a -E '^[a-z]+ (out|err|partial) [0-9]+$' "$2/$f" >/tmp/rust.hdr
  diff /tmp/go.hdr /tmp/rust.hdr | head -6
  cmp "$1/$f" "$2/$f" | head -1
done
exit 1
