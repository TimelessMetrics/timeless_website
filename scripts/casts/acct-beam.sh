#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/_common.sh"
BEAM_DIR="${TIMELESS_BEAM_ACCT_DIR:-$HOME/Documents/elixir/timeless_beam_acct}"
NODE="beam_cast@$(hostname -s)"
COOKIE="beam_cast"
LOG="$(mktemp)"
NODE_PID=""

cleanup() {
  if [ -n "$NODE_PID" ]; then
    kill "$NODE_PID" 2>/dev/null || true
    wait "$NODE_PID" 2>/dev/null || true
  fi
  rm -f "$LOG"
}
trap cleanup EXIT

cd "$BEAM_DIR"
elixir --sname beam_cast --cookie "$COOKIE" -S mix run --no-start \
  "$ROOT/scripts/casts/demos/beam_watch_node.exs" >"$LOG" 2>&1 &
NODE_PID=$!

for _ in $(seq 1 80); do
  grep -q "ready for watch" "$LOG" 2>/dev/null && break
  sleep 0.25
done
sleep 4

p "mix timeless_beam_acct.watch $NODE --cookie $COOKIE"
python3 "$CAST_DIR/tui_drive.py" --cols 110 --rows 30 --startup 1.6 --tail 2.5 -- \
  mix timeless_beam_acct.watch "$NODE" --cookie "$COOKIE" <<'KEYS'
2.2 \x1b[B
1.6 \x1b[B
1.8 2
2.2 \x1b[B
1.2 \x1b[B
2.0 3
2.4 \x1b[B
1.8 4
2.4 \x1b[B
1.8 1
1.5 s
1.6 a
1.6 l
2.2
KEYS
sleep 1.5
