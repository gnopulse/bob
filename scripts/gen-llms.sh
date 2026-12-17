#!/usr/bin/env bash
# Writes llms.txt: the guide in docs/llms-head.md, the tested example realm,
# then the API reference of every package from gno doc, so the reference
# always matches the code. scripts/test.sh fails when llms.txt is stale.
#
#   scripts/gen-llms.sh          # rewrite llms.txt
#   scripts/gen-llms.sh --check  # exit 1 if llms.txt is out of date
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/env.sh

gen() {
  cat docs/llms-head.md
  echo '```go'
  cat r/bob/dev/tipjar/v0/tipjar.gno
  echo '```'
  echo
  echo '# Part 2: API reference'
  echo
  echo 'Generated from the source with `gno doc -all`. Paths are the repo'"'"'s `gno.land/p/bob/...`; on onyx-1 use `gno.land/p/nym-bobkit001/...`.'
  for p in ui chart action diagram svg; do
    echo
    echo "## package $p"
    echo
    echo '```'
    # gno doc escapes markdown characters; inside a code block they read as is.
    v=v0; case $p in ui|action) v=v1 ;; esac
    (cd "p/bob/$p/$v" && gno doc -all .) | sed -e 's/\\\([][*_<>]\)/\1/g'
    echo '```'
  done
}

if [[ "${1:-}" == "--check" ]]; then
  if ! diff -q <(gen) llms.txt >/dev/null 2>&1; then
    echo "llms.txt is out of date: run scripts/gen-llms.sh" >&2
    exit 1
  fi
  echo "llms.txt ok"
else
  gen > llms.txt
  echo "wrote llms.txt ($(wc -l < llms.txt | tr -d ' ') lines)"
fi
