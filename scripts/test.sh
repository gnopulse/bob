#!/usr/bin/env bash
# Runs every check: gno lint and tests (unit tests and filetests), the
# signing page's tests, and the consistency checks.
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/env.sh

echo "== gno fmt"
gno fmt -diff ./p/... ./r/... >/dev/null || { gno fmt -diff ./p/... ./r/...; echo "run: gno fmt -w ./p/... ./r/..." >&2; exit 1; }
echo "== gno lint"
gno lint ./p/... ./r/...
echo "== gno test"
gno test ./p/... ./r/...
echo "== mainnet BRICK (bricks/v1 plus mainnet/ files)"
# The gnoland-1 build adds mainnet/r/bob/bricks/v1/*.gno to BRICK. Test that
# copy under a scratch path, since two packages cannot share a path.
tmp=r/bob/dev/zzmain/bricks/v1
rm -rf r/bob/dev/zzmain
trap 'rm -rf r/bob/dev/zzmain' EXIT
mkdir -p "$tmp/filetests"
cp r/bob/bricks/v1/*.gno mainnet/r/bob/bricks/v1/*.gno "$tmp/"
cp r/bob/bricks/v1/filetests/*.gno mainnet/r/bob/bricks/v1/filetests/*.gno "$tmp/filetests/"
printf 'module = "gno.land/%s"\ngno = "0.9"\n' "$tmp" > "$tmp/gnomod.toml"
find "$tmp" -name '*.gno' -exec sed -i.bak "s#r/bob/bricks/v1#$tmp#g" {} + && find "$tmp" -name '*.bak' -delete
gno test "./$tmp"
rm -rf r/bob/dev/zzmain
echo "== signing page"
node --test web/sign/core.test.js
node --check web/deploy/deploy.js
echo "== consistency"
python3 scripts/check_local_types.py
python3 scripts/check_palette.py
python3 scripts/check_icons.py
python3 scripts/check_networks.py
scripts/gen-llms.sh --check
echo "all checks passed"
