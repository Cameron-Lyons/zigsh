#!/usr/bin/env bash
#
# Variable-name validation must stay centralized.
# Past mistake: ba8368ff introduced shell_utils.isValidVarName, then getopts and
# parser.isValidName re-copied the same [A-Za-z_][A-Za-z0-9_]* logic by hand.
# Use shell_utils.isValidVarName for whole names and types.isNameStart/Cont for
# character scans.
#
set -o nounset
set -o pipefail
set -o errexit

REPO_ROOT=$(cd "$(dirname "$0")/../.."; pwd)
cd "$REPO_ROOT"

failed=0

if ! grep -q 'types.isNameStart' src/shell_utils.zig || ! grep -q 'types.isNameCont' src/shell_utils.zig; then
  cat >&2 <<'EOF'
garden/03-varname-helpers: shell_utils.isValidVarName must use types.isNameStart/isNameCont.
Keep one character-class implementation in types.zig.
EOF
  failed=1
fi

if rg -n --glob '*.zig' -e 'fn isValidName\(' src; then
  cat >&2 <<'EOF'
garden/03-varname-helpers: found a local isValidName helper.
Call shell_utils.isValidVarName instead of reimplementing POSIX name rules.
EOF
  failed=1
fi

# The getopts-style hand-rolled full-name check that regrew after ba8368ff.
if rg -n --glob '*.zig' -e 'isAlphabetic\(varname' src || rg -n --glob '*.zig' -e "varname\[0\] != '_' and !std\.ascii\.isAlphabetic" src; then
  cat >&2 <<'EOF'
garden/03-varname-helpers: found hand-rolled varname alphabetic checks.
Use `const invalid = !shell_utils.isValidVarName(varname);` instead.
EOF
  failed=1
fi

# Full-name validators outside shell_utils/types that re-state start+cont rules.
if rg -n --glob '*.zig' -e "!= '_' and !std\.ascii\.isAlphabetic" src | grep -v 'src/shell_utils.zig' | grep -v 'src/types.zig'; then
  cat >&2 <<'EOF'
garden/03-varname-helpers: found duplicated name-start checks.
Use types.isNameStart (scanners) or shell_utils.isValidVarName (whole names).
EOF
  failed=1
fi

exit "$failed"
