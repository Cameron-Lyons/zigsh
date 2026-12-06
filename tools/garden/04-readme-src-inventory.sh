#!/usr/bin/env bash
#
# README "Project structure" must match the tree. Past mistake: README listed
# errors.zig (never present / long gone) and omitted shell_utils.zig, builtins/,
# and the test_*.zig files — called out again as a follow-up in #20.
#
set -o nounset
set -o pipefail
set -o errexit

REPO_ROOT=$(cd "$(dirname "$0")/../.."; pwd)
cd "$REPO_ROOT"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Extract the first fenced block after "## Project structure".
awk '
  /^## Project structure/ {in_section=1; next}
  in_section && /^```/ {in_block=!in_block; next}
  in_section && in_block {print}
  in_section && /^## / && !in_block {exit}
' README.md >"$tmp/structure.txt"

if ! test -s "$tmp/structure.txt"; then
  printf 'garden/04-readme-src-inventory: could not parse Project structure block in README.md\n' >&2
  exit 1
fi

failed=0

# Every listed src/... path must exist.
while read -r line; do
  # Match "path.zig" or "dir/file.zig" at the start of an entry line.
  file=$(printf '%s\n' "$line" | sed -E 's/^[[:space:]]+//;s/[[:space:]]+.*//' | grep -E '\.zig$' || true)
  if test -z "$file"; then
    continue
  fi
  path="src/$file"
  if ! test -e "$path"; then
    printf 'garden/04-readme-src-inventory: README lists missing file: %s\n' "$path" >&2
    printf 'Remove the stale entry or restore the file. Do not document phantoms like errors.zig.\n' >&2
    failed=1
  fi
  printf '%s\n' "$file" >>"$tmp/listed.txt"
done <"$tmp/structure.txt"

# Every Zig file under src/ must be listed.
find src -type f -name '*.zig' | sed 's|^src/||' | sort >"$tmp/actual.txt"
if test -f "$tmp/listed.txt"; then
  sort -u "$tmp/listed.txt" >"$tmp/listed_sorted.txt"
else
  : >"$tmp/listed_sorted.txt"
fi

missing=$(comm -23 "$tmp/actual.txt" "$tmp/listed_sorted.txt" || true)
if test -n "$missing"; then
  printf 'garden/04-readme-src-inventory: src Zig files missing from README Project structure:\n' >&2
  printf '%s\n' "$missing" | sed 's/^/  src\//' >&2
  printf 'Add them to the Project structure block in README.md.\n' >&2
  failed=1
fi

# Builtins list: README must point at metadata.zig instead of a stale hand list.
if ! grep -q 'builtins/metadata.zig' README.md; then
  printf 'garden/04-readme-src-inventory: README must cite src/builtins/metadata.zig as the builtins source of truth.\n' >&2
  failed=1
fi

exit "$failed"
