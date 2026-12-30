#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Print, as a JSON list, the kernels that need a module: the commits YAAP pushed
# to the branch that have no asset yet, and the ones listed in TARGET.shipped. Each item
# is what build.sh takes after TARGET: "COMMIT" or "COMMIT SHIPPED".
#   kernel/pending.sh TARGET [HOW_MANY]
# Only the last HOW_MANY pushes (4, over a month) count, on purpose: older kernels are in
# ROMs that nobody should still be on, and one that no longer builds would be tried forever.
# HAVE: names of the assets already published, one per line.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
TARGET=$1 MAX=${2:-4}
# shellcheck source=kernel/waffle.conf
. "$HERE/$TARGET.conf"
missing() { ! printf '%s\n' "${HAVE:-}" | grep -qx "$TARGET-$1-r$REVISION.ko"; }
{
  gh api "repos/$KERNEL_REPO/activity?ref=refs/heads/$KERNEL_BRANCH&per_page=30" \
    --jq '.[] | select(.activity_type != "branch_deletion") | .after[0:8]' |
    head -n "$MAX" | while read -r h; do
      if missing "$h"; then echo "$h"; fi
    done
  grep -v '^#' "$HERE/$TARGET.shipped" | while read -r shipped commit; do
    if missing "$shipped"; then echo "$commit $shipped"; fi
  done
} | python3 -c 'import json, sys; print(json.dumps(sys.stdin.read().splitlines()))'
