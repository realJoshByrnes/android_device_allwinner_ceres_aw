#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Apply the TWRP source patches in patches/ to a synced TWRP tree.
#   usage: tools/apply_patches.sh /path/to/twrp-tree
# The patches change bootable/recovery only. They were made against TWRP branch twrp-11
# (base commit recorded in each patch header). Safe to re-run: already-applied patches are skipped.
set -e
TREE="$1"
[ -n "$TREE" ] && [ -d "$TREE/bootable/recovery" ] || { echo "usage: $0 /path/to/twrp-tree" >&2; exit 1; }
HERE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$TREE/bootable/recovery"
for p in "$HERE"/patches/*.patch; do
  if git apply --check "$p" 2>/dev/null; then
    git apply "$p" && echo "applied   $(basename "$p")"
  elif git apply --check -R "$p" 2>/dev/null; then
    echo "already applied: $(basename "$p")"
  else
    echo "FAILED: $(basename "$p") does not apply to this tree" >&2; exit 1
  fi
done
