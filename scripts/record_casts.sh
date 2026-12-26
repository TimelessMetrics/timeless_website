#!/usr/bin/env bash
# Record every asciinema example into priv/static/casts/.
#
# Requires: asciinema, mix/Elixir with the project deps fetched, sqlite3 with
# extension loading, and the local Timeless repositories (timeless-sqlite,
# timeless-acct, timeless_beam_acct). Override locations with:
#   TIMELESS_SQLITE_DIR (or legacy TIMELESS_LIBSQL_DIR), TIMELESS_BEAM_ACCT_DIR, TIMELESS_ACCT_DIR
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$DIR/.." && pwd)"
OUT="$ROOT/priv/static/casts"
CASTS_DIR="$ROOT/scripts/casts"
mkdir -p "$OUT"

CASTS=(
  libsql-tour
  libsql-compression
  libsql-housekeeping
  metrics-embedded
  metrics-http
  metrics-alerts
  metrics-forecasting
  logs-embedded
  logs-http
  traces-embedded
  traces-subscriptions
  traces-http
  phoenix-doctor
  phoenix-dashboards
  stack-overview
  acct-linux-once
  acct-linux-record
  acct-linux-watch
  acct-beam
)

for id in "${CASTS[@]}"; do
  printf 'Recording %s...\n' "$id"
  asciinema rec --headless --overwrite -f asciicast-v2 \
    --window-size 110x30 --idle-time-limit 2 \
    --title "$id" \
    --command "bash $CASTS_DIR/$id.sh" \
    "$OUT/$id.cast" >/dev/null
done

printf 'Recorded %d casts into %s\n' "${#CASTS[@]}" "$OUT"
