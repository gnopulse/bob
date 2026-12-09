#!/usr/bin/env bash
# Runs a local chain with every Bob package loaded, and gnoweb on
# http://127.0.0.1:8888. Edits reload automatically.
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/env.sh
exec gnodev local -chain-id dev \
  -web-listener 127.0.0.1:8888 -node-rpc-listener 127.0.0.1:26657 \
  -add-account g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5=100000000000ugnot "$@"
