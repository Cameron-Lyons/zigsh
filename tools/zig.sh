#!/usr/bin/env bash
#
# Resolve a usable Zig binary for this repo and execute it.
#
set -o nounset
set -o pipefail
set -o errexit

REPO_ROOT=$(cd "$(dirname "$0")/.."; pwd)
FETCH_ZIG="$REPO_ROOT/tools/fetch-zig.sh"
ZIG_BIN_ENV=${ZIG_BIN:-}

usage() {
  cat <<'EOF'
Usage:
  tools/zig.sh [--print-path] [zig args...]

Behavior:
  1. Use $ZIG_BIN if set.
  2. Use a local .toolchains/ Zig that matches the pinned download channel.
  3. Use zig from PATH only when its version matches build.zig.zon's minimum.
  4. Otherwise download the pinned channel (default 0.16.0) into .toolchains/.
EOF
}

minimum_zig_version() {
  local zon="$REPO_ROOT/build.zig.zon"
  local line
  line=$(grep -E 'minimum_zig_version[[:space:]]*=' "$zon" | head -n 1 || true)
  if test -z "$line"; then
    return 1
  fi
  printf '%s\n' "$line" | sed -E 's/.*minimum_zig_version[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/'
}

zig_version_ok() {
  local zig_bin=$1
  local minimum=$2
  local version
  version=$("$zig_bin" version 2>/dev/null) || return 1
  # Accept exact minimum or any newer X.Y.Z / X.Y.Z-dev that sorts after minimum
  # for the common case of pinned major.minor.patch.
  if test "$version" = "$minimum"; then
    return 0
  fi
  case "$version" in
    "$minimum"+*|"$minimum"-*) return 0 ;;
  esac
  # Loose major.minor gate: 0.16.x is ok when minimum is 0.16.0
  local min_mm ver_mm
  min_mm=$(printf '%s\n' "$minimum" | sed -E 's/^([0-9]+\.[0-9]+).*/\1/')
  ver_mm=$(printf '%s\n' "$version" | sed -E 's/^([0-9]+\.[0-9]+).*/\1/')
  if test "$min_mm" = "$ver_mm"; then
    return 0
  fi
  return 1
}

resolve_zig() {
  if test -n "$ZIG_BIN_ENV"; then
    printf '%s\n' "$ZIG_BIN_ENV"
    return 0
  fi

  if local_zig=$("$FETCH_ZIG" --print-existing-path 2>/dev/null); then
    printf '%s\n' "$local_zig"
    return 0
  fi

  local minimum
  minimum=$(minimum_zig_version || true)
  if test -n "$minimum" && command -v zig >/dev/null 2>&1; then
    if zig_version_ok "$(command -v zig)" "$minimum"; then
      command -v zig
      return 0
    fi
  fi

  "$FETCH_ZIG" --print-path
}

print_path=false
while test $# -gt 0; do
  case "$1" in
    --print-path)
      print_path=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      break
      ;;
    *)
      break
      ;;
  esac
done

resolved_zig=$(resolve_zig)

if test "$print_path" = true; then
  printf '%s\n' "$resolved_zig"
  exit 0
fi

if test $# -eq 0; then
  usage >&2
  exit 2
fi

exec "$resolved_zig" "$@"
