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

printf 'Recording a short local store to rewind through...\n'
timeless-acct run --data-dir "$STORE" --interval 1 --process-interval 1 --flush-interval 1 \
  >/dev/null 2>&1 &
COLLECTOR_PID=$!
sleep 3.5
bash -c 'sleep 0.2; ls /nonexistent >/dev/null 2>&1; true' &
sleep 1.2
kill -INT "$COLLECTOR_PID" 2>/dev/null || true
wait "$COLLECTOR_PID" 2>/dev/null || true
COLLECTOR_PID=""
sleep 0.3

p "timeless-acct watch --data-dir \"\$STORE\" --print 110x26"
timeless-acct watch --data-dir "$STORE" --print 110x26
sleep 3.5
