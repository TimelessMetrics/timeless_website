---
title: TimelessTraces
description: Embedded OpenTelemetry span storage and compression for Elixir — direct SDK export, trace lookup, filtered queries, live tail, and OTLP/Jaeger HTTP endpoints.
section: SQLite & libSQL
order: 40
repo: https://github.com/TimelessMetrics/timeless_traces
docs_url: https://hexdocs.pm/timeless_traces
---

# TimelessTraces

**Embedded OpenTelemetry span storage and compression for Elixir
applications.**

TimelessTraces receives spans directly from the OpenTelemetry Erlang SDK (no
HTTP, no protobuf hop), compresses them with OpenZL columnar blocks (~12.9× on
rich spans), and indexes them for trace-level and span-level queries. Zero
external infrastructure is required.

It is part of the embedded stack with TimelessMetrics and TimelessLogs.
TimelessPhoenix configures it on the shared libSQL extension (`engine: :libsql`);
as a standalone application its default is the legacy block engine unless you
set `engine: :libsql`.

## Install and configure

```elixir
def deps do
  [
    {:timeless_traces, "~> 1.11"}
  ]
end
```

```elixir
# config/config.exs
config :timeless_traces,
  storage: :disk,             # :disk or :memory
  data_dir: "priv/span_stream",
  flush_interval: 1_000,      # ms between auto-flushes
  max_buffer_size: 1_000      # spans before forced flush
```

Configure the OpenTelemetry exporter so spans land in the embedded store:

```elixir
config :opentelemetry, traces_exporter: {TimelessTraces.Exporter, []}
```

TimelessPhoenix does this automatically when it owns traces.

Common retention options (milliseconds/entries or age/size):

| Option | Meaning |
|---|---|
| `:retention_max_age` | Seconds to keep spans |
| `:retention_max_size` | Byte cap (`nil` = unlimited) |
| `:retention_check_interval` | Milliseconds between checks |
| `:compression` | `:openzl` (default) or `:zstd` |

## Span shape

`TimelessTraces.Span` carries `trace_id`, `span_id`, `parent_span_id`, `name`,
`kind` (`:internal`, `:server`, `:client`, `:producer`, `:consumer`),
`start_time` (ns), `end_time` (ns), `duration_ns`, `status` (`:ok`, `:error`,
`:unset`), `status_message`, `attributes`, `events`, `resource`, and
`instrumentation_scope`. Rich span data — links, trace state/flags, schema
URLs, dropped counts — is preserved.

## Querying

```elixir
{:ok, result} = TimelessTraces.query(filters)
# %TimelessTraces.Result{entries: [%Span{}, ...], total: n, limit: 100, offset: 0}
```

| Filter | Type | Description |
|---|---|---|
| `:name` | string | Case-insensitive substring on span name |
| `:service` | string | Exact match on `service.name` in attributes or resource |
| `:kind` | atom | `:internal`, `:server`, `:client`, `:producer`, `:consumer` |
| `:status` | atom | `:ok`, `:error`, `:unset` |
| `:min_duration` / `:max_duration` | integer | Duration bounds in nanoseconds |
| `:since` / `:until` | DateTime or integer | Start-time bounds (DateTime or unix ns) |
| `:trace_id` | string | Exact trace ID |
| `:attributes` | map | All key/value pairs must match (string compare) |
| `:limit` / `:offset` | integer | Page size (default 100) / skip |
| `:order` | `:desc` (default) / `:asc` | Newest or oldest first |
| `:count_total` | boolean | Exact total (default `true`); `false` for fastest bounded page |

```elixir
# errors from one service in the last hour
TimelessTraces.query(
  service: "api-gateway",
  status: :error,
  since: DateTime.add(DateTime.utc_now(), -3600))

# slow server spans (>100ms)
TimelessTraces.query(kind: :server, min_duration: 100_000_000)

# attribute match
TimelessTraces.query(attributes: %{"http.method" => "POST", "http.status_code" => "500"})

# fast pagination without the exact count
{:ok, page1} = TimelessTraces.query(status: :error, limit: 50, count_total: false)
```

### Trace lookup

```elixir
{:ok, spans} = TimelessTraces.trace("abc123def456789012345678abcdef01")
```

This uses the trace index, reading only blocks known to contain spans from
that trace, and returns spans sorted by start time. On disk the trace index
stores packed binary trace IDs for compactness while remaining compatible with
legacy text rows.

### Service discovery

```elixir
{:ok, services} = TimelessTraces.services()
{:ok, ops} = TimelessTraces.operations("my_app")
```

### Live subscriptions

Subscribers receive spans as they arrive, before they are written to storage:

```elixir
TimelessTraces.subscribe()                          # all spans
TimelessTraces.subscribe(status: :error)            # errors only
TimelessTraces.subscribe(kind: :server)
TimelessTraces.subscribe(service: "api-gateway")
TimelessTraces.subscribe(status: :error, service: "api-gateway")
```

Messages are `{:timeless_traces, :span, %TimelessTraces.Span{}}`.

{{cast:traces-embedded}}

## Live tail

A subscription in a GenServer or LiveView is a complete live tail: filter on
arrival, keep the last N spans, print or push to the UI. The `timeless_traces_dashboard`
LiveDashboard page includes a ready-made **Live Tail** tab.

{{cast:traces-subscriptions}}

## HTTP API

Enable the HTTP interface (OTLP JSON ingest + Jaeger-compatible query):

```elixir
config :timeless_traces, http: true
# or config :timeless_traces, http: [port: 10428, bearer_token: "secret"]
```

The application starts the configured HTTP server on both engines; you can
also mount `{TimelessTraces.HTTP, port: 10428}` directly in your supervision
tree. TimelessPhoenix 2.x does not serve embedded HTTP APIs itself; use the
Rust data-plane services for network APIs in a stack deployment.

| Method | Path | Purpose |
|---|---|---|
| POST | `/insert/opentelemetry/v1/traces` | OTLP JSON ingest |
| GET | `/select/jaeger/api/services` | List services |
| GET | `/select/jaeger/api/services/:service/operations` | Operations for a service |
| GET | `/select/jaeger/api/traces` | Search traces |
| GET | `/select/jaeger/api/traces/:trace_id` | Get a full trace |
| GET | `/health` | Health check (no auth) |
| GET | `/api/v1/flush` | Force buffer flush |
| POST | `/api/v1/backup` | Online backup |

### OTLP JSON ingest

```bash
curl -X POST http://localhost:10428/insert/opentelemetry/v1/traces \
  -H 'Content-Type: application/json' \
  -d '{
    "resourceSpans": [{
      "resource": {"attributes": [
        {"key": "service.name", "value": {"stringValue": "my-service"}}
      ]},
      "scopeSpans": [{
        "scope": {"name": "my-library", "version": "1.0.0"},
        "spans": [{
          "traceId": "abc123def456789012345678abcdef01",
          "spanId": "1234567890abcdef",
          "name": "GET /users",
          "kind": 2,
          "startTimeUnixNano": "1705312200000000000",
          "endTimeUnixNano": "1705312200050000000",
          "status": {"code": 1},
          "attributes": [
            {"key": "http.method", "value": {"stringValue": "GET"}},
            {"key": "http.status_code", "value": {"intValue": 200}}
          ]
        }]
      }]
    }]
  }'
```

Kinds: 1/internal, 2/server, 3/client, 4/producer, 5/consumer. Status codes:
0/unset, 1/ok, 2/error. Attribute values: `stringValue`, `intValue`,
`doubleValue`, `boolValue`. Returns `200 {"partialSuccess":{}}`, `400` on bad
JSON, `413` over 10 MB.

### Jaeger query

```bash
curl http://localhost:10428/select/jaeger/api/services
curl http://localhost:10428/select/jaeger/api/services/my-service/operations
curl 'http://localhost:10428/select/jaeger/api/traces?service=my-service&operation=GET+/users&limit=20'
curl 'http://localhost:10428/select/jaeger/api/traces?service=api&minDuration=100ms'
curl http://localhost:10428/select/jaeger/api/traces/abc123def456789012345678abcdef01
```

Search parameters: `service`, `operation`, `start`/`end` (microseconds),
`limit`, `minDuration`/`maxDuration` (e.g. `100ms`, `2s`, `500us`, or
nanoseconds without a suffix). Responses are Jaeger JSON, so Jaeger UI can
point at TimelessTraces.

{{cast:traces-http}}

## Query optimization

- `:service` matches `service.name` terms through the inverted index.
- `:kind`, `:status`, and `:trace_id` use index terms / the trace index.
- `:since`/`:until` prune blocks by timestamp metadata.
- `:min_duration`/`:max_duration` use per-block duration bounds before exact
  filtering.
- Indexed attribute filters cover `host`, `host.name`, `service.name`,
  `http.method`, `http.status_code`, `http.route`, `db.system`, `rpc.system`,
  `messaging.system`; arbitrary attributes are exact in-memory filters.
- `:name` substring search is an in-memory filter.
- Use `count_total: false` when a bounded page is enough.

Benchmarked on 500K spans: all spans (limit 100) ~442 ms with OpenZL, error
status ~148 ms, service filter ~243 ms, trace lookup ~5.7 ms.

## Storage and operations

Spans buffer in memory and flush into compressed blocks (`flush_interval`,
`max_buffer_size`, or `'flush'`). Retention runs periodically; `optimize`
recompresses blocks; backups use `/api/v1/backup` or SQLite tools. See the
repository `docs/getting_started.md`, `docs/querying.md`, `docs/http_api.md`,
`docs/subscriptions.md`, `docs/storage.md`, `docs/operations.md`,
`docs/telemetry.md`, `docs/configuration.md`, and `docs/architecture.md`.
