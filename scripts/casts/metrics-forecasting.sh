#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/_common.sh"
cd "$ROOT"
p "mix run --no-start scripts/casts/demos/metrics_forecasting.exs"
sleep 0.4
MIX_ENV=dev mix run --no-start scripts/casts/demos/metrics_forecasting.exs
sleep 1.5
