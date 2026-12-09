#!/usr/bin/env bash
# Builds the pinned gno toolchain (gno, gnokey, gnodev, gnoweb) into
# $BOB_TOOLS, outside the repo so gnodev does not load gno's own examples
# as Bob packages. v1.8.1 is the version onyx-1 and gnoland-1 serve.
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/env.sh
GNO_VERSION="${GNO_VERSION:-v1.8.1}"

mkdir -p "$BOB_TOOLS/bin"
if [ ! -d "$GNOROOT/.git" ]; then
  git clone --depth 1 --branch "$GNO_VERSION" https://github.com/gnolang/gno.git "$GNOROOT"
fi
have="$(git -C "$GNOROOT" describe --tags 2>/dev/null || true)"
if [ "$have" != "$GNO_VERSION" ]; then
  echo "error: $GNOROOT is at ${have:-unknown}, want $GNO_VERSION; remove it and rerun" >&2
  exit 1
fi

# CGO is off: nothing here needs it, and it avoids broken macOS SDK links.
export CGO_ENABLED=0
(cd "$GNOROOT/gnovm" && go build -o "$BOB_TOOLS/bin/gno" ./cmd/gno)
(cd "$GNOROOT/gno.land" && go build -o "$BOB_TOOLS/bin/gnokey" ./cmd/gnokey)
(cd "$GNOROOT/gno.land" && go build -o "$BOB_TOOLS/bin/gnoweb" ./cmd/gnoweb)
(cd "$GNOROOT/contribs/gnodev" && go build -o "$BOB_TOOLS/bin/gnodev" .)
echo "tools ready in $BOB_TOOLS/bin ($GNO_VERSION)"
