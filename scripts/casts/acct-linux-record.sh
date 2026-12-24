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

p "STORE=\$(mktemp -d)"
printf '  %s\n' "$STORE"
sleep 0.3

p "timeless-acct run --data-dir \"\$STORE\" --interval 1 --process-interval 1 --flush-interval 1 &"
timeless-acct run --data-dir "$STORE" --interval 1 --process-interval 1 --flush-interval 1 \
  >"$STORE/collector.log" 2>&1 &
COLLECTOR_PID=$!
sleep 1.8

p "sh -c 'sleep 0.2; ls /nonexistent; true' &   sh -c 'sleep 0.1; false' &   sleep 3.2 &"
bash -c 'sleep 0.2; ls /nonexistent >/dev/null 2>&1; true' &
bash -c 'sleep 0.1; false' &
bash -c 'sleep 1.4; true' &
sleep 3.0

p "kill -INT \$COLLECTOR_PID; wait \$COLLECTOR_PID"
kill -INT "$COLLECTOR_PID" 2>/dev/null || true
wait "$COLLECTOR_PID" 2>/dev/null || true
COLLECTOR_PID=""
cat "$STORE/collector.log"
sleep 0.4

p "timeless-acct top --data-dir \"\$STORE\" -n 5"
timeless-acct top --data-dir "$STORE" -n 5
sleep 0.4

p "timeless-acct exits --data-dir \"\$STORE\" --since -1m --comm sleep -n 6"
timeless-acct exits --data-dir "$STORE" --since -1m --comm sleep -n 6
sleep 0.4

p "timeless-acct trees --data-dir \"\$STORE\" --since -1m --comm ls --width 56"
timeless-acct trees --data-dir "$STORE" --since -1m --comm ls --width 56
sleep 0.5
sleep 1.5
