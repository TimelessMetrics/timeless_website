#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/_common.sh"

STORE="$(mktemp -d)"
COLLECTOR_PID=""
cleanup() {
  [ -n "$COLLECTOR_PID" ] && kill -INT "$COLLECTOR_PID" 2>/dev/null || true
  rm -rf "$STORE"
}
trap cleanup EXIT

# Record a short local store with a mix of host activity and a job tree.
timeless-acct run --data-dir "$STORE" --interval 1 --process-interval 1 --flush-interval 1 \
  >/dev/null 2>&1 &
COLLECTOR_PID=$!
sleep 2

bash -c 'sleep 0.2; ls /nonexistent >/dev/null 2>&1; true' &
bash -c 'sleep 0.15; false' &
bash -c 'sleep 1.4; true' &
bash -c 'end=$((SECONDS + 4)); while [ $SECONDS -lt $end ]; do :; done' &
sleep 4.5

kill -INT "$COLLECTOR_PID" 2>/dev/null || true
wait "$COLLECTOR_PID" 2>/dev/null || true
COLLECTOR_PID=""
sleep 0.5

p "timeless-acct watch --data-dir \"\$STORE\" --at -4s"
python3 "$CAST_DIR/tui_drive.py" --cols 110 --rows 30 --startup 1.5 --tail 2.5 -- \
  timeless-acct watch --data-dir "$STORE" --at -4s <<'KEYS'
2.2 \x1b[B
1.6 \x1b[B
1.8 2
2.2 \x1b[B
1.2 \x1b[B
2.0 3
2.4 \x1b[B
1.6 4
2.4 \x1b[B
1.8 1
1.4 \x1b[D
1.8 \x1b[C
1.6 l
1.4 a
1.6 s
2.0
KEYS
sleep 1.5
