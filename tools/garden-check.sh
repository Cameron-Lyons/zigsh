#!/usr/bin/env bash
#
# Run every structural garden check under tools/garden/.
# Add a new weed by dropping an executable *.sh there; this runner picks it up.
#
set -o nounset
set -o pipefail
set -o errexit

REPO_ROOT=$(cd "$(dirname "$0")/.."; pwd)
GARDEN_DIR="$REPO_ROOT/tools/garden"

if ! test -d "$GARDEN_DIR"; then
  printf 'garden-check: missing %s\n' "$GARDEN_DIR" >&2
  exit 1
fi

shopt -s nullglob
checks=("$GARDEN_DIR"/*.sh)
if test "${#checks[@]}" -eq 0; then
  printf 'garden-check: no checks in %s\n' "$GARDEN_DIR" >&2
  exit 1
fi

failed=0
for check in "${checks[@]}"; do
  name=$(basename "$check")
  if bash "$check"; then
    printf 'PASS %s\n' "$name"
  else
    printf 'FAIL %s\n' "$name" >&2
    failed=1
  fi
done

exit "$failed"
