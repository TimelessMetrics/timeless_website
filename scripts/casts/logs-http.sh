#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/_common.sh"
cd "$ROOT"
p "mix run --no-start scripts/casts/demos/logs_http_server.exs &"
MIX_ENV=dev mix run --no-start scripts/casts/demos/logs_http_server.exs >/dev/null 2>&1 &
SERVER_PID=$!
trap 'kill $SERVER_PID 2>/dev/null || true; wait $SERVER_PID 2>/dev/null || true' EXIT
sleep 0.5
wait_url http://127.0.0.1:19428/select/logsql/stats
sleep 0.4

p "curl -s -o /dev/null -w 'HTTP %{http_code}\\n' -X POST http://127.0.0.1:19428/insert/jsonline -d '"
printf '  {"_msg":"Request completed","level":"info","service":"web","request_id":"abc123"}\n'
printf '  {"_msg":"Connection timeout","level":"error","service":"api","status":"504"}\n'
printf '  {"_msg":"Cache miss","level":"warning","service":"api","cache":"redis"}'\''\n'
curl -s -o /dev/null -w 'HTTP %{http_code}\n' -X POST http://127.0.0.1:19428/insert/jsonline -d '{"_msg":"Request completed","level":"info","service":"web","request_id":"abc123"}
{"_msg":"Connection timeout","level":"error","service":"api","status":"504"}
{"_msg":"Cache miss","level":"warning","service":"api","cache":"redis"}'
sleep 0.4

p "curl -s http://127.0.0.1:19428/api/v1/flush"
curl -s http://127.0.0.1:19428/api/v1/flush
echo
sleep 0.4

p "curl -s 'http://127.0.0.1:19428/select/logsql/query?level=error'"
curl -s 'http://127.0.0.1:19428/select/logsql/query?level=error'
sleep 0.3

p "curl -s 'http://127.0.0.1:19428/select/logsql/query?message=timeout'"
curl -s 'http://127.0.0.1:19428/select/logsql/query?message=timeout'
sleep 0.3

p "curl -s http://127.0.0.1:19428/select/logsql/stats | python3 -m json.tool"
curl -s http://127.0.0.1:19428/select/logsql/stats | python3 -m json.tool
sleep 0.4
sleep 1.5
