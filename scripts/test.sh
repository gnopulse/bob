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
echo "== signing page"
node --test web/sign/core.test.js
node --check web/deploy/deploy.js
echo "== consistency"
python3 scripts/check_palette.py
python3 scripts/check_icons.py
python3 scripts/check_networks.py
scripts/gen-llms.sh --check
echo "all checks passed"
