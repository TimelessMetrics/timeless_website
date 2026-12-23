---
title: TimelessLogs
description: Embedded log compression and indexing for Elixir — Logger capture, filtered queries, lazy streams, live subscriptions, and a VictoriaLogs-compatible HTTP API.
section: SQLite & libSQL
order: 30
repo: https://github.com/awksedgreep/timeless_logs
docs_url: https://hexdocs.pm/timeless_logs
---

# TimelessLogs

**Embedded log compression and indexing for Elixir applications.**

Add one dependency, configure a data directory, and your application gets
compressed, searchable logs with zero external infrastructure. Logs are written
to raw blocks, compacted with OpenZL (~12.8× on real logs), and indexed in
SQLite for crash-safe persistence.

The default engine is the shared libSQL extension (`timeless_sqlite_ext`)
bundled with `timeless_metrics`/TimelessPhoenix. The index keeps level terms
plus low-cardinality metadata keys; message substring search still scans
message text inside matching blocks.

## Install and configure

```elixir
def deps do
  [
    {:timeless_logs, "~> 1.11"}
  ]
end
```

```elixir
# config/config.exs
config :timeless_logs,
  data_dir: "priv/timeless_logs"
```

That is enough: TimelessLogs installs itself as a `:logger` handler on
application start, so every `Logger` call is captured, compressed, and indexed.
The usual `Logger` metadata is stored as log metadata.

Common options:

| Option | Meaning |
|---|---|
| `:data_dir` | Directory for the store |
| `:storage` | `:disk` (default) or `:memory` |
| `:retention_max_age` | Seconds before old entries are pruned |
| `:retention_max_size` | Byte cap (`nil` = unlimited) |
| `:retention_check_interval` | Milliseconds between retention checks |
| `:compression` | Compression algorithm/level (default OpenZL level 9) |
| `:field_scan_limit` | Max entries sampled for field discovery (default 100,000) |

## Entry shape

```elixir
%TimelessLogs.Entry{
  timestamp: 1700000000000000,   # microseconds since epoch
  level: :error,                 # :debug | :info | :warning | :error
  message: "Connection timeout",
  metadata: %{"service" => "api", "path" => "/checkout"}
}
```

## Querying

```elixir
{:ok, result} = TimelessLogs.query(filters)
```

`result` is a `%TimelessLogs.Result{entries: [...], total: n, limit: l, offset: o}`.

| Filter | Type | Description |
|---|---|---|
| `:level` | atom | Exact level: `:debug`, `:info`, `:warning`, `:error` |
| `:message` | string | Case-insensitive substring on message text |
| `:since` / `:until` | DateTime or integer | Time bounds (integer = unix microseconds) |
| `:metadata` | map | Exact metadata key/value match (atom or string keys) |
| `:limit` | integer | Max entries (default 100) |
| `:offset` | integer | Skip N entries (default 0) |
| `:order` | `:desc` (default) or `:asc` | Newest-first or oldest-first |

```elixir
# All errors
{:ok, result} = TimelessLogs.query(level: :error)

# Last hour for a service, searching text
{:ok, result} = TimelessLogs.query(
  level: :error,
  message: "timeout",
  metadata: %{service: "api"},
  since: DateTime.add(DateTime.utc_now(), -3600))

# Pagination
{:ok, page2} = TimelessLogs.query(level: :error, limit: 50, offset: 50, order: :asc)
```

### Semantic metadata aliases

For cross-framework ingestion, `host` and `service` expand to common aliases:

- `host` → `host.name`, `host`, `hostname`, `node`
- `service` → `service.name`, `service`, `application`

This applies to both `query/1` and `subscribe/1`.

### Streaming large results

`stream/1` returns a lazy stream that decompresses blocks on demand, keeping
memory constant:

```elixir
TimelessLogs.stream(level: :error) |> Enum.take(10)

TimelessLogs.stream(since: DateTime.add(DateTime.utc_now(), -86_400))
|> Stream.filter(fn entry -> String.contains?(entry.message, "timeout") end)
|> Enum.to_list()
```

### Field discovery

```elixir
TimelessLogs.field_values("service", scan_limit: 10_000)
TimelessLogs.field_names()
```

Both sample at most `field_scan_limit` entries by default (`full_scan: true` to
opt into a full-store scan).

## Live subscriptions

Subscribers receive entries as they arrive, before they are written to disk:

```elixir
TimelessLogs.subscribe()                          # all entries
TimelessLogs.subscribe(level: :error)             # only errors
TimelessLogs.subscribe(metadata: %{service: "payments"})
TimelessLogs.subscribe(level: :error, metadata: %{service: "payments"})
```

Messages are `{:timeless_logs, :entry, %TimelessLogs.Entry{}}`. Call
`TimelessLogs.unsubscribe/0` to stop.

{{cast:logs-embedded}}

## HTTP API (VictoriaLogs compatible)

Enable it in config:

```elixir
config :timeless_logs, http: true
# or custom port / auth:
config :timeless_logs, http: [port: 9428, bearer_token: "secret"]
```

With `engine: :libsql`, mount the HTTP server explicitly in your supervision
tree — the libSQL supervisor starts the store only:

```elixir
children = [
  {TimelessLogs.HTTP, port: 9428}
]
```

TimelessPhoenix 2.x does not serve embedded HTTP APIs itself; use the Rust
data-plane services for network APIs in a stack deployment.

| Method | Path | Purpose |
|---|---|---|
| GET | `/health` | Health check (no auth) |
| POST | `/insert/jsonline` | NDJSON log ingest |
| GET | `/select/logsql/query` | Query logs with filters |
| GET | `/select/logsql/stats` | Storage statistics |
| GET | `/api/v1/flush` | Force buffer flush |
| POST | `/api/v1/backup` | Online backup |

> When mounting `TimelessLogs.HTTP` against an embedded libSQL store,
> `/select/logsql/stats` is the reliable readiness check; stack deployments use
> the Rust data-plane server for the full production HTTP surface.

### Ingest

```bash
curl -X POST 'http://localhost:9428/insert/jsonline' -d '
{"_msg":"Request completed","_time":"2024-01-15T10:30:00Z","level":"info","request_id":"abc123"}
{"_msg":"Connection timeout","level":"error","service":"api"}
{"_msg":"Cache miss","_time":1705312200,"level":"warning","cache":"redis"}'
```

`_time` accepts ISO 8601, unix seconds as integer or string, or omitted for
"now". `level` accepts debug/info/warning/warn/error. All other fields become
metadata. Returns `204` on success, `200` with counts if some lines failed,
`413` over 10 MB.

### Query

```bash
curl 'http://localhost:9428/select/logsql/query?level=error&limit=50'
curl 'http://localhost:9428/select/logsql/query?level=error&start=2024-01-15T09:30:00Z'
curl 'http://localhost:9428/select/logsql/query?message=timeout'
curl 'http://localhost:9428/select/logsql/stats'
```

Params: `level`, `message`, `start`, `end`, `limit`, `offset`, `order`
(`asc`/`desc`). Response is NDJSON with `_time`, `_msg`, `level`, and metadata
fields.

The POST query endpoint accepts a supported LogsQL subset: message terms,
level/metadata/time filters, `sort`, `limit`, `offset`, `stats count()`, and
grouped counts with extraction. Unsupported pipes or boolean operators return
HTTP 400 rather than silently changing meaning.

{{cast:logs-http}}

## Performance and indexing

- **Inverted index** — level and declared low-cardinality metadata keys skip
  blocks that cannot match.
- **Time pruning** — `:since`/`:until` skip blocks outside the range.
- **Parallel decompression** — multi-block queries decompress blocks in
  parallel.
- **Streaming queries** — unordered scans and count queries stream one block
  at a time.

Benchmarked with 1.1M indexed entries: an indexed metadata lookup takes ~0.6
ms, last hour + `level=error` ~2.4 ms, last hour all levels ~4.4 ms, message
substring across everything ~420 ms.

## Storage and operations

Logs buffer in memory (8,192 entries trigger an automatic flush); `'flush'`
persists the buffer into compressed blocks. Retention runs periodically
according to `retention_max_age`/`retention_max_size`; `optimize` merges small
blocks and recompresses. Backups use the HTTP backup endpoint or SQLite backup
tools; the index and data blocks live in the store directory.

See `docs/getting_started.md`, `docs/querying.md`, `docs/http_api.md`,
`docs/subscriptions.md`, `docs/storage.md`, `docs/operations.md`,
`docs/telemetry.md`, `docs/configuration.md`, and `docs/architecture.md` in the
repository.
