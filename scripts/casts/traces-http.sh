#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/_common.sh"
cd "$ROOT"
p "mix run --no-start scripts/casts/demos/traces_http_server.exs &"
MIX_ENV=dev mix run --no-start scripts/casts/demos/traces_http_server.exs >/dev/null 2>&1 &
SERVER_PID=$!
trap 'kill $SERVER_PID 2>/dev/null || true; wait $SERVER_PID 2>/dev/null || true' EXIT
sleep 0.5
wait_url http://127.0.0.1:10429/health
sleep 0.4

p "curl -s http://127.0.0.1:10429/health | python3 -m json.tool"
curl -s http://127.0.0.1:10429/health | python3 -m json.tool
sleep 0.3

p "curl -s -o /dev/null -w 'HTTP %{http_code}\\n' -X POST http://127.0.0.1:10429/insert/opentelemetry/v1/traces \\"
printf '  -H \047Content-Type: application/json\047 -d @- <<\047JSON\047\n'
cat <<'JSON'
  {"resourceSpans":[{
    "resource":{"attributes":[
      {"key":"service.name","value":{"stringValue":"checkout-service"}}
    ]},
    "scopeSpans":[{
      "scope":{"name":"demo","version":"1.0.0"},
      "spans":[{
        "traceId":"abc123def456789012345678abcdef01",
        "spanId":"1234567890abcdef",
        "name":"GET /checkout",
        "kind":2,
        "startTimeUnixNano":"1700000000000000000",
        "endTimeUnixNano":"1700000000050000000",
        "status":{"code":1},
        "attributes":[
          {"key":"http.method","value":{"stringValue":"GET"}},
          {"key":"http.status_code","value":{"intValue":200}}
        ]
      }]
    }]
  }]}
JSON
curl -s -o /dev/null -w 'HTTP %{http_code}\n' -X POST http://127.0.0.1:10429/insert/opentelemetry/v1/traces \
  -H 'Content-Type: application/json' \
  -d '{"resourceSpans":[{"resource":{"attributes":[{"key":"service.name","value":{"stringValue":"checkout-service"}}]},"scopeSpans":[{"scope":{"name":"demo","version":"1.0.0"},"spans":[{"traceId":"abc123def456789012345678abcdef01","spanId":"1234567890abcdef","name":"GET /checkout","kind":2,"startTimeUnixNano":"1700000000000000000","endTimeUnixNano":"1700000000050000000","status":{"code":1},"attributes":[{"key":"http.method","value":{"stringValue":"GET"}},{"key":"http.status_code","value":{"intValue":200}}]}]}]}]}'
sleep 0.4

p "curl -s http://127.0.0.1:10429/api/v1/flush"
curl -s http://127.0.0.1:10429/api/v1/flush
echo
sleep 0.4

p "curl -s http://127.0.0.1:10429/select/jaeger/api/services"
curl -s http://127.0.0.1:10429/select/jaeger/api/services
echo
sleep 0.3

p "curl -s 'http://127.0.0.1:10429/select/jaeger/api/traces?service=checkout-service&limit=5' | python3 -m json.tool"
curl -s 'http://127.0.0.1:10429/select/jaeger/api/traces?service=checkout-service&limit=5' | python3 -m json.tool
sleep 0.3

p "curl -s http://127.0.0.1:10429/select/jaeger/api/traces/abc123def456789012345678abcdef01 | python3 -m json.tool"
curl -s http://127.0.0.1:10429/select/jaeger/api/traces/abc123def456789012345678abcdef01 | python3 -m json.tool
sleep 0.4
sleep 1.5
