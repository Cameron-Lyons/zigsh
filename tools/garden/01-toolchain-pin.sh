#!/usr/bin/env bash
#
# Default Zig download channel must stay pinned to build.zig.zon's
# minimum_zig_version. Tracking "master" caused a silent break on main:
# tools/zig.sh fetched 0.18.0-dev, then build.zig failed with
# "no field named 'args' in struct 'Build'" (b.args removed in 0.17+).
#
set -o nounset
set -o pipefail
set -o errexit

REPO_ROOT=$(cd "$(dirname "$0")/../.."; pwd)
cd "$REPO_ROOT"

default_line=$(grep -E 'ZIG_DOWNLOAD_CHANNEL:-[^}]+' tools/fetch-zig.sh | head -n 1 || true)
if test -z "$default_line"; then
  printf 'garden/01-toolchain-pin: could not find ZIG_DOWNLOAD_CHANNEL default\n' >&2
  exit 1
fi

default_channel=$(printf '%s\n' "$default_line" | sed -E 's/.*ZIG_DOWNLOAD_CHANNEL:-([^}]+)}.*/\1/')
if test "$default_channel" = master; then
  cat >&2 <<'EOF'
garden/01-toolchain-pin: default ZIG_DOWNLOAD_CHANNEL is "master".
Pin it to build.zig.zon's minimum_zig_version (currently 0.16.0).
Fetching master re-breaks the build whenever Zig removes APIs this repo still uses.
EOF
  exit 1
fi

min_line=$(grep -E 'minimum_zig_version[[:space:]]*=' build.zig.zon | head -n 1 || true)
if test -z "$min_line"; then
  printf 'garden/01-toolchain-pin: missing minimum_zig_version in build.zig.zon\n' >&2
  exit 1
fi
minimum=$(printf '%s\n' "$min_line" | sed -E 's/.*minimum_zig_version[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/')

if test "$default_channel" != "$minimum"; then
  cat >&2 <<EOF
garden/01-toolchain-pin: channel pin ($default_channel) != minimum_zig_version ($minimum).
Keep tools/fetch-zig.sh's default CHANNEL and build.zig.zon in lockstep when bumping Zig.
EOF
  exit 1
fi
