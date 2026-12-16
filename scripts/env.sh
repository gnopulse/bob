# Source this to put Bob's pinned gno toolchain on PATH:
#   . scripts/env.sh
# The toolchain is gno v1.9.0, the version onyx and mainnet run, so lint
# applies the chain's own type checks. scripts/setup-tools.sh builds it into
# $BOB_TOOLS.
export BOB_TOOLS="${BOB_TOOLS:-${XDG_CACHE_HOME:-$HOME/.cache}/bob-tools}"
export GNOROOT="$BOB_TOOLS/gno"
export PATH="$BOB_TOOLS/bin:$PATH"
