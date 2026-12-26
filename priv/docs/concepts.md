---
title: Concepts
description: Signals, compression, buffering, durability, retention, rollups, and deployment shapes shared across the Timeless family.
section: Start Here
order: 30
---

# Concepts

## Signals and their units

Timeless keeps three signal types separate, with the native unit each producer
and consumer already uses:

| Signal | Virtual table | Timestamp unit | Primary payload |
|---|---|---|---|
| Metrics | `timeless_metrics` | seconds | float value + JSON labels |
| Logs | `timeless_logs` | milliseconds | level + message + typed JSON metadata |
| Traces | `timeless_traces` | nanoseconds | span fields, attributes, events, resource |

Keep these units in mind when writing SQL, retention cutoffs, and HTTP
parameters. The Elixir APIs use the same units, while query filters accept
`DateTime` structs for convenience.

## Compression

Data is stored in compressed **blocks** per series or per time chunk.

- Metrics use Gorilla-style compressed time series. Each distinct
  `(name, labels)` pair is its own series, so one host's data never dilutes
  another's compression. Typical fleets land around **18.9×** once chunks
  compact to the 2,048-point target; short or noisy chunks compress less.
- Logs use OpenZL-compressed blocks plus a SQLite index. The default OpenZL
  level 9 balances speed and compression at roughly **15.0×**.
- Traces use OpenZL columnar blocks and a trace-id index, averaging about
  **12.9×** on rich spans.

The demogen tour in the repo seeds 37.1 million rows — 29.2M metric samples in
full 2,048-point chunks, 5M logs, 2.88M spans — and reports:

```text
metrics  29,196,288 samples  raw   467 MB -> stored  24.7 MB  (18.9x)
logs      5,000,000 entries  raw   542 MB -> stored  36.2 MB  (15.0x)
traces    2,880,684 spans    raw   719 MB -> stored  55.8 MB  (12.9x)
total    raw 1728 MB -> stored 117 MB (14.8x)
```

The compression ratio reported by the dashboards and stats APIs has a strict
definition: **raw ingested bytes vs stored data-block bytes**. Indexes, WAL,
and whole-file size are excluded from every stored figure and ratio above.

## Buffering and durability

The three signals differ in when a write becomes durable:

### Metrics

A metric point is stored when its transaction commits. A bare `INSERT` is its
own transaction and creates one chunk per series written. Group writes into one
transaction (one scrape, a few seconds of samples) to get fewer, larger chunks
and far higher throughput. `INSERT INTO metrics(metrics) VALUES ('flush')` has
nothing extra to persist; it applies retention.

### Logs and traces

Log and trace inserts land in an in-memory buffer:

- Buffered rows are immediately readable by the writing connection.
- Buffered rows are **not durable** until flushed. If the process dies, the
  buffer is lost — never the already-flushed blocks.
- Inserting `'flush'` compresses the buffer into blocks inside the database in
  the current transaction.
- The buffer auto-flushes when it grows (8,192 entries by default).

Rule of thumb: call `flush` at your loss-tolerance cadence and before backups.
The Elixir apps, dashboards, and stack flush on a schedule and on shutdown.

## Maintenance commands

Every timeless virtual table has a hidden column named after the table. Insert
a string into it to run a command:

```sql
INSERT INTO logs(logs) VALUES ('flush');
INSERT INTO logs(logs) VALUES ('optimize');
INSERT INTO metrics(metrics) VALUES ('compact');
INSERT INTO metrics(metrics) VALUES ('prune:' || (unixepoch() - 30*86400));
```

| Command | Effect |
|---|---|
| `flush` | Persist buffered logs/traces; apply metrics retention |
| `optimize` | Merge small log/trace blocks and recompress them; optional entry budget `optimize:<entries>` |
| `compact` | Merge small metric chunks; resumable `compact-step:...` for bounded sweeps |
| `prune:<ts>` | Drop whole blocks older than timestamp `ts` in the table's unit |
| `rollups:none` / `clear-rollups` | Metrics tables: disable or remove persisted rollup tiers |

All of them are transactional and safe to run repeatedly. There are no
background jobs by design: put a prune and optionally an optimize in your cron
or backup job.

## Retention and rollups

- **timeless-sqlite** gives you `prune:<ts>` and rollup declarations at table
  creation. Retention works on whole blocks: a block straddling the cutoff is
  kept, so retention is "at least this long".
- **TimelessMetrics** retains raw points and builds hourly/daily rollup tiers
  according to its schema (`raw_retention_seconds`, `daily_retention_seconds`).
  Defaults are 7 days raw and 365 days daily in the embedded libraries; the
  stack defaults are longer (90 days raw, 365 days daily).
- **TimelessLogs** supports `retention_max_age`, `retention_max_size`, and a
  periodic check interval. Defaults are 7 days in the embedded site libraries
  and 90 days in the stack.
- **TimelessTraces** has the same age/size retention settings and checks.
- **timeless-acct** defaults to 7 days raw samples with rollups at
  `5m@30d,1h@180d`, 30-day log/exit retention, 30-day span retention, and a 2 GB
  store limit.

## Query acceleration

Indexes prune blocks before decompression:

- Metrics: `name` and `ts` ranges push down to matching chunks; JSON label
  filters are applied after decompression, so always include `name` and a time
  range when possible.
- Logs: level and declared `index_keys` use an inverted term index. Arbitrary
  metadata keys are stored but not accelerated. `message_contains` provides an
  exact case-insensitive literal substring predicate that can be bounded.
- Traces: trace-id lookup uses the trace index; `service`, `name`, `kind`,
  `status`, time ranges, and duration bounds are pushed down. Declared
  `attribute_indexes` accelerate common attribute keys. `count_total: false`
  skips exact totals for the fastest bounded page.

## Embedded vs external ownership

- In an Elixir/Phoenix application, the libraries can own the stores
  in-process (embedded mode) — simple, no extra services.
- In a production stack, the Rust data-plane services own the libSQL databases
  exclusively for metrics, logs, and traces, and Phoenix talks to them over
  HTTP. TimelessPhoenix 2.x embedded engines no longer serve their own HTTP
  endpoints; use the Rust services for network APIs alongside the same data
  directories. See [timeless_stack](/docs/stack).

## Deployment shapes

1. **One SQLite file** — load the extension in any tool or script; everything
   lives in one `.db`.
2. **Embedded Elixir** — add the libraries to your app; data sits in
   `priv/...` or a configured data directory.
3. **Phoenix LiveDashboard** — `timeless_phoenix` embeds the three stores and
   mounts full dashboard pages.
4. **All-in-one container** — `timeless_stack` runs metrics (8428), logs
   (9428), traces (10428), and the UI (5556) with the Rust data plane.
5. **Local accounting stores** — `timeless-acct` keeps three SQLite/libSQL
   databases (metrics, logs, traces) in a local store directory, queryable by
   SQL, the CLI, or a canvas.

## Identity conventions

Phoenix-originated logs and spans carry standard resource fields so they line
up with other OpenTelemetry producers:

- Logs include canonical `service.name` and `host.name`, plus convenience
  aliases `service` and `host`.
- Request-scoped logs include `trace_id` and `span_id`.
- Phoenix request spans are tagged with `service.name` and `host.name`.
- Existing `config :opentelemetry, :resource` values are preserved; Timeless
  only fills missing fields.
- Resolution prefers configured resource attributes, then `OTEL_SERVICE_NAME`,
  `HOSTNAME`, release name, node name, and `:inet.gethostname/0`.
