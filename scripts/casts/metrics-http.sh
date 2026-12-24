#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/_common.sh"
cd "$ROOT"
p "mix run --no-start scripts/casts/demos/metrics_http_server.exs &"
MIX_ENV=dev mix run --no-start scripts/casts/demos/metrics_http_server.exs >/dev/null 2>&1 &
SERVER_PID=$!
trap 'kill $SERVER_PID 2>/dev/null || true; wait $SERVER_PID 2>/dev/null || true' EXIT
sleep 0.5
wait_url http://127.0.0.1:18429/health
sleep 0.4

p "curl -s http://127.0.0.1:18429/health | python3 -m json.tool"
curl -s http://127.0.0.1:18429/health | python3 -m json.tool
sleep 0.3

p "MS=\$(( \$(date +%s) * 1000 ))"
MS=$(( $(date +%s) * 1000 ))
sleep 0.3

p "curl -s -o /dev/null -w 'HTTP %{http_code}\\n' -X POST http://127.0.0.1:18429/api/v1/import \\
  -d '{\"metric\":{\"__name__\":\"cpu_usage\",\"host\":\"web-1\"},\"values\":[73.2,74.1],\"timestamps\":[\$((MS-60000)),\$MS]}'"
curl -s -o /dev/null -w 'HTTP %{http_code}\n' -X POST http://127.0.0.1:18429/api/v1/import \
  -d "{\"metric\":{\"__name__\":\"cpu_usage\",\"host\":\"web-1\"},\"values\":[73.2,74.1],\"timestamps\":[$((MS-60000)),$MS]}"
sleep 0.3

p "curl -s -o /dev/null -w 'HTTP %{http_code}\\n' -X POST http://127.0.0.1:18429/api/v1/import/prometheus \\
  --data-binary 'cpu_usage{host=\"web-2\"} 81.0 \$MS'"
curl -s -o /dev/null -w 'HTTP %{http_code}\n' -X POST http://127.0.0.1:18429/api/v1/import/prometheus \
  --data-binary "cpu_usage{host=\"web-2\"} 81.0 $MS"
sleep 1.0

p "curl -s 'http://127.0.0.1:18429/api/v1/query?metric=cpu_usage&host=web-1'"
curl -s 'http://127.0.0.1:18429/api/v1/query?metric=cpu_usage&host=web-1'
echo
sleep 0.3

p "curl -s 'http://127.0.0.1:18429/api/v1/query_range?metric=cpu_usage&from=-1h&step=60&aggregate=avg'"
curl -s 'http://127.0.0.1:18429/api/v1/query_range?metric=cpu_usage&from=-1h&step=60&aggregate=avg'
echo
sleep 0.3

p "curl -s 'http://127.0.0.1:18429/api/v1/export?metric=cpu_usage&from=-1h'"
curl -s 'http://127.0.0.1:18429/api/v1/export?metric=cpu_usage&from=-1h'
echo
sleep 0.4
sleep 1.5
