#!/usr/bin/env bash
#
# find_local_zig must honor CHANNEL. Before this check, any zig-* under
# .toolchains/ was returned, so ZIG_DOWNLOAD_CHANNEL=0.16.0 still selected a
# leftover 0.18.0-dev toolchain and the build kept failing.
#
set -o nounset
set -o pipefail
set -o errexit

REPO_ROOT=$(cd "$(dirname "$0")/../.."; pwd)
cd "$REPO_ROOT"

if ! grep -q 'zig_matches_channel' tools/fetch-zig.sh; then
  cat >&2 <<'EOF'
garden/02-local-zig-matches-channel: tools/fetch-zig.sh is missing zig_matches_channel.
Local toolchain lookup must filter by CHANNEL, not return the first zig binary found.
EOF
  exit 1
fi

if ! grep -q 'find_local_zig "\$target" "\$CHANNEL"' tools/fetch-zig.sh; then
  cat >&2 <<'EOF'
garden/02-local-zig-matches-channel: find_local_zig is not called with CHANNEL.
Pass the download channel into local lookup so a stale master toolchain cannot
override an explicit version pin.
EOF
  exit 1
fi

# Behavioral proof against a mismatched local toolchain, when one is present.
if test -d .toolchains; then
  mismatched=$(find .toolchains -maxdepth 2 -type f -name zig 2>/dev/null | head -n 20 || true)
  if test -n "$mismatched"; then
    # If only non-0.16 toolchains exist, --print-existing-path must fail (not
    # return them) when CHANNEL defaults to the pinned version.
    if ! ZIG_DOWNLOAD_CHANNEL=0.16.0 tools/fetch-zig.sh --print-existing-path >/tmp/zigsh-garden-existing.path 2>/dev/null; then
      : # expected when 0.16.0 is not installed yet
    else
      existing=$(cat /tmp/zigsh-garden-existing.path)
      version=$("$existing" version)
      case "$version" in
        0.16.0|0.16.0+*|0.16.0-*) ;;
        *)
          cat >&2 <<EOF
garden/02-local-zig-matches-channel: CHANNEL=0.16.0 resolved to $existing ($version).
Local lookup must not return a toolchain from a different channel.
EOF
          exit 1
          ;;
      esac
    fi
  fi
fi
