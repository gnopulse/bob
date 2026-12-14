#!/usr/bin/env bash
# Copies the packages to build/<namespace>/, rewritten for a namespace you
# own on the target chain: a registered name or your g1 address.
#
#   scripts/build-deploy.sh g1yourAddress
#
# gno.land/p/bob/... becomes gno.land/p/<namespace>/..., and the same for
# realms and for links between them. Tests, filetests and the dev-only
# kitchen realm are left out: they are not needed on chain and every byte
# stored costs a deposit.
set -euo pipefail
cd "$(dirname "$0")/.."
ns="${1:-}"
if ! [[ "$ns" =~ ^([a-z][a-z0-9_-]{2,}|g1[02-9ac-hj-np-z]{38})$ ]]; then
  echo "usage: $0 <namespace>   (a registered name or a g1 address)" >&2
  exit 2
fi
out="build/$ns"
rm -rf "$out"
for dir in p/bob/svg/v0 p/bob/ui/v0 p/bob/chart/v0 p/bob/action/v0 r/bob/bricks/v0 r/bob/gallery/v0 \
           p/bob/ui/v1 p/bob/action/v1 r/bob/bricks/v1 r/bob/gallery/v1; do
  dest="$out/${dir%%/bob/*}/$ns/${dir#*/bob/}"
  mkdir -p "$dest"
  for f in "$dir"/*.gno "$dir"/gnomod.toml; do
    case "$f" in *_test.gno) continue ;; esac
    sed -e "s#gno.land/p/bob/#gno.land/p/$ns/#g" \
        -e "s#gno.land/r/bob/#gno.land/r/$ns/#g" \
        -e "s#\"/r/bob/#\"/r/$ns/#g" \
        -e "s#(/r/bob/#(/r/$ns/#g" \
        "$f" > "$dest/$(basename "$f")"
  done
done
if grep -rn 'gno.land/[pr]/bob/\|"/r/bob/' "$out"; then
  echo "error: references to the bob namespace remain" >&2
  exit 1
fi
echo "built $out:"
find "$out" -name gnomod.toml -exec dirname {} \; | sed "s#^$out/#  gno.land/#" | sort
