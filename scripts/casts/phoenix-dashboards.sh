#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/_common.sh"
cd "$ROOT"
STORE="$(mktemp -d)"
trap 'rm -rf "$STORE"' EXIT
p "OBSERVABILITY_DATA_DIR=\"\$STORE\" DEMO_TRAFFIC=false mix run scripts/casts/demos/phoenix_dashboards.exs"
sleep 0.4
OBSERVABILITY_DATA_DIR="$STORE" DEMO_TRAFFIC=false OTEL_BSP_SCHEDULE_DELAY_MILLIS=100 MIX_ENV=dev \
  mix run scripts/casts/demos/phoenix_dashboards.exs 2>&1 \
  | sed -n '/== Dashboard data/,$p'
sleep 1.5
