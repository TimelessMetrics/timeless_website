#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/_common.sh"
BEAM_DIR="${TIMELESS_BEAM_ACCT_DIR:-$HOME/Documents/elixir/timeless_beam_acct}"
p "mix run --no-start scripts/casts/demos/acct_beam.exs"
sleep 0.4
cd "$BEAM_DIR"
MIX_ENV=dev mix run --no-start "$ROOT/scripts/casts/demos/acct_beam.exs"
sleep 1.5
