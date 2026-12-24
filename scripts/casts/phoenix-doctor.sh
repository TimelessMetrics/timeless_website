#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/_common.sh"
cd "$ROOT"
STORE="$(mktemp -d)"
trap 'rm -rf "$STORE"' EXIT

p "mix phx.routes | grep -E 'dashboard|timeless'"
mix phx.routes | grep -E 'dashboard|timeless'
sleep 2.0

p "OBSERVABILITY_DATA_DIR=\"\$STORE\" DEMO_TRAFFIC=false mix run -e 'TimelessPhoenix.doctor()'"
OBSERVABILITY_DATA_DIR="$STORE" DEMO_TRAFFIC=false MIX_ENV=dev mix run -e 'TimelessPhoenix.doctor()' 2>&1 \
  | sed -n '/== timeless_phoenix doctor ==/,/^verdict/p'
sleep 0.4
sleep 4.0
