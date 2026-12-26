---
title: timeless-sqlite
description: The SQLite/libSQL extension at the heart of Timeless — three compressed telemetry virtual tables, SQL queries, maintenance commands, and compression accounting.
section: SQLite & libSQL
order: 10
repo: https://github.com/TimelessMetrics/timeless-sqlite
---

# timeless-sqlite

**Compressed metrics, logs, and traces inside SQLite or libSQL.**

`timeless-sqlite` is a loadable extension that adds three virtual table types
to an ordinary SQLite-compatible database. It keeps compressed blocks, indexes,
rollups, and maintenance metadata in that database, so the host keeps SQLite
transactions, WAL, backup, and libSQL deployment choices.

Think of it as **FTS5 for telemetry**: load one extension, create the table
types you need, and query them with SQL. No server or daemon is required for the
SQLite path.

## Install and load

Build the extension from source (Rust toolchain and stock `sqlite3`):

```bash
git clone https://github.com/TimelessMetrics/timeless-sqlite
cd timeless-sqlite
cargo build --release -p timeless-ext
# target/release/libtimeless_ext.so  (.dylib on macOS)
```

Prebuilt native archives for Linux x86-64, Linux AArch64, and macOS Apple
Silicon are published on the [GitHub releases page](https://github.com/TimelessMetrics/timeless-sqlite/releases);
see `docs/ARTIFACTS.md` in the repo for the canonical installation and checksum
procedure.

Load it like any SQLite extension:

```sql
-- inside sqlite3
.load ./target/release/libtimeless_ext
```

```sql
-- or from SQL, if the client allows loading
SELECT load_extension('./target/release/libtimeless_ext');
```

> **macOS note:** Apple's built-in `/usr/bin/sqlite3` refuses to load
> extensions. Install a real one (`brew install sqlite`) and use it.

Everything lives inside the existing `.db` file — same transactions, same
whole-database backups, same supported replication.

{{cast:libsql-tour}}

## Creating tables

```sql
CREATE VIRTUAL TABLE metrics USING timeless_metrics;
CREATE VIRTUAL TABLE logs USING timeless_logs(index_keys='service,host,status');
CREATE VIRTUAL TABLE traces USING timeless_traces;
```

Each table type has a fixed schema plus optional arguments. `timeless_logs`
takes `index_keys='k1,k2,...'` (up to 28 keys, fixed at creation) to decide
which metadata fields get inverted-index acceleration. `timeless_traces` takes
`attribute_indexes='[{"scope":"span","path":"/http.method"}]'` to declare a
bounded attribute-index allowlist.

## Storing metrics

```sql
CREATE VIRTUAL TABLE metrics USING timeless_metrics;
```

| Column | Type | Required | Notes |
|---|---|---|---|
| `name` | TEXT | yes | metric name, e.g. `'cpu_usage'` |
| `ts` | INTEGER | yes | unix timestamp in **seconds** |
| `value` | REAL | yes | the measurement |
| `labels` | TEXT | no | flat JSON object of strings, e.g. `'{"host":"web1"}'` |

Each distinct `(name, labels)` pair is a separate series, compressed
independently. Labels must be a flat JSON object with string values; numbers,
booleans, and nested objects are rejected.

```sql
INSERT INTO metrics(name, ts, value, labels) VALUES
  ('cpu_usage', 1753000000, 42.5, '{"host":"web1"}'),
  ('cpu_usage', 1753000015, 43.1, '{"host":"web1"}'),
  ('cpu_usage', 1753000030, 41.9, '{"host":"web1"}');

INSERT INTO metrics(metrics) VALUES ('flush');

-- latest-style range and a 5-minute downsample
SELECT ts, value FROM metrics
 WHERE name = 'cpu_usage' AND ts >= 1753000000 AND ts < 1753003600;

SELECT (ts / 300) * 300 AS bucket, avg(value)
  FROM metrics
 WHERE name = 'cpu_usage' AND ts >= 1753000000
 GROUP BY bucket ORDER BY bucket;

-- label filter with SQLite JSON functions
SELECT ts, value FROM metrics
 WHERE name = 'cpu_usage'
   AND json_extract(labels, '$.host') = 'web1';
```

`name = ...` and `ts` ranges push down into the storage engine so only matching
chunks are decompressed. Label filters via `json_extract` run after
decompression — always include `name` and a `ts` range when you can.

### Ingesting a Prometheus scrape

A raw Prometheus scrape body can be inserted directly, skipping row-by-row
inserts:

```bash
curl -s myhost:9100/metrics -o /tmp/scrape.prom
sqlite3 mydata.db \
  ".load ./target/release/libtimeless_ext" \
  "INSERT INTO metrics(metrics) VALUES (readfile('/tmp/scrape.prom'));
   INSERT INTO metrics(metrics) VALUES ('flush');"
```

Malformed lines are counted and skipped, like a real Prometheus server. The
extension also has a high-throughput packed binary batch format for programs
that write off the hot path (see the SQL API reference in the repo).

## Storing logs

```sql
CREATE VIRTUAL TABLE logs USING timeless_logs(index_keys='service,path,status');
```

| Column | Type | Required | Notes |
|---|---|---|---|
| `ts` | INTEGER | yes | unix timestamp in **milliseconds** |
| `level` | TEXT | yes | `debug`, `info`, `notice`, `warning`, `error`, `critical`, `alert`, `emergency` |
| `message` | TEXT | yes | the log line |
| `metadata` | TEXT | no | canonical typed JSON object; nested values survive |
| each index key | TEXT | hidden | usable in SELECT/WHERE/INSERT |
| `message_contains` | TEXT | hidden query input | exact case-insensitive literal substring |
| `max_work_entries` | INTEGER | hidden query input | bound work before SQLite receives rows |

Every `index_keys` key becomes a real hidden column. Insert through it as a
convenience (the values merge into metadata):

```sql
INSERT INTO logs(ts, level, message, metadata) VALUES
  (1753000000123, 'error', 'payment declined: card_expired',
   '{"service":"payments","path":"/api/charge","status":"402"}');

INSERT INTO logs(ts, level, message, service, path, status) VALUES
  (1753000000456, 'info', 'charge ok', 'payments', '/api/charge', '200');

INSERT INTO logs(logs) VALUES ('flush');

-- every predicate here is index-accelerated
SELECT ts, level, message FROM logs
 WHERE service = 'payments' AND level = 'error' AND ts > 1753000000000;

-- exact literal substring, bounded
SELECT * FROM logs
 WHERE message_contains = 'timeout' AND ts >= :start
   AND max_work_entries = 100000
 ORDER BY ts DESC LIMIT 100;
```

Pick low-to-medium cardinality keys for `index_keys` (`service`, `host`,
`status`, `env`). Keep high-cardinality identifiers like `request_id` in
metadata: they are stored and returned but not term-indexed. `LIKE '%x%'`
works but scans candidate blocks; use `message_contains` or declare
`message_index='trigram'` at creation when substring pruning matters.

## Storing traces

```sql
CREATE VIRTUAL TABLE traces USING timeless_traces(
  attribute_indexes='[{"scope":"span","path":"/http.method"}]'
);
```

Core columns: `trace_id`, `span_id`, `parent_span_id`, `name`, `service`,
`kind`, `status`, `start_ts` (nanoseconds), `duration_ns`, `attributes` (typed
JSON), `status_description`, `events`, `resource`, `instrumentation_scope`,
`links`, `trace_state`, `trace_flags`, and dropped-count/schema fields.

IDs accept 32/16-char hex TEXT or packed BLOB. On output they are BLOBs — use
`hex()` for display:

```sql
INSERT INTO traces(trace_id, span_id, name, service, kind, status, start_ts, duration_ns)
VALUES ('4bf92f3577b34da6a3ce929d0e0e4736', '00f067aa0ba902b7',
        'GET /api/charge', 'payments', 'server', 'error',
        1753000000123000000, 8500000);

INSERT INTO traces(traces) VALUES ('flush');

-- reassemble one trace
SELECT hex(span_id), hex(parent_span_id), name, service, duration_ns
  FROM traces
 WHERE trace_id = x'4bf92f3577b34da6a3ce929d0e0e4736'
 ORDER BY start_ts;

-- failed spans for one service in a window
SELECT hex(trace_id), name, duration_ns, start_ts
  FROM traces
 WHERE service = 'payments' AND status = 'error' AND start_ts >= :since
 ORDER BY start_ts DESC LIMIT 50;
```

Trace lookup uses a dedicated trace-id index. Equality on `service`, `name`,
`kind`, `status`, ranges on `start_ts`, and duration bounds are pushed down.
`service` is derived from `service.name` in attributes or resource, falling
back to the explicit column.

## Durability and flush

- **Metrics** commit with the transaction. A bare insert is one transaction and
  one chunk per series; group writes for throughput and smaller files.
- **Logs and traces** land in an in-memory buffer. Buffered rows are readable
  immediately by your connection but are lost on crash until flushed.
  `'flush'` persists them; the buffer auto-flushes as it grows.
- Flushed blocks are crash-safe. Commands are transactional and idempotent.

## Housekeeping

```sql
-- merge and recompress logs/traces blocks
INSERT INTO logs(logs) VALUES ('optimize');
INSERT INTO traces(traces) VALUES ('optimize');

-- merge small metrics chunks; optional bounded sweep
INSERT INTO metrics(metrics) VALUES ('compact');
INSERT INTO metrics(metrics) VALUES ('compact-step:64');

-- retention (whole blocks older than the cutoff)
INSERT INTO logs(logs) VALUES ('prune:' || ((unixepoch() - 7*86400) * 1000));
INSERT INTO traces(traces) VALUES ('prune:' || ((unixepoch() - 72*3600) * 1000000000));
INSERT INTO metrics(metrics) VALUES ('prune:' || (unixepoch() - 30*86400));
```

To keep freed pages returned to the OS, enable incremental auto-vacuum on a
fresh database **before any other statement**:

```sql
PRAGMA auto_vacuum = INCREMENTAL;
PRAGMA journal_mode = WAL;
```

`DROP TABLE metrics` removes its shadow storage. There are no background jobs:
put a prune (and maybe an optimize) in the same cron job as your backup.

{{cast:libsql-housekeeping}}

## Compression report

The repo's `timeless_demo` generator seeds a realistic fleet into its own
tables and streams progress plus a storage report comparing raw bytes and
compressed blocks. With compacted 2,048-point metric chunks (37.1M rows total):

```text
  metrics     29,196,288 samples  raw    467 MB -> stored   24.7 MB  ( 18.9x, 0.8 B/sample)
  logs         5,000,000 entries  raw    542 MB -> stored   36.2 MB  ( 15.0x, 7.2 B/entry)
  traces       2,880,684 spans    raw    719 MB -> stored   55.8 MB  ( 12.9x, 19.4 B/span)
  total    raw 1728 MB -> stored 117 MB (14.8x)
```

The report counts data blocks only; indexes, WAL, and SQLite page overhead are
excluded from every stored size and ratio.

{{cast:libsql-compression}}

## Capabilities and versioning

The project is pre-1.0. Extension and Rust signal-server versions move
together and negotiate capabilities at startup; matching version strings alone
are not sufficient. Use `SELECT timeless_capabilities()` to inspect:

```sql
SELECT json_extract(timeless_capabilities(), '$.signals.metrics.sample_types');
-- ["float64"]
```

The current metric sample type is one IEEE-754 float per timestamp; native
histograms are false, and classic Prometheus `_bucket`/`_sum`/`_count` series
are ordinary float series. See `docs/COMPATIBILITY.md` and
`docs/SQL_API_REFERENCE.md` in the repository for the full contract.

## Network access

The extension is embedded. For network SQL (PostgreSQL-wire/Hrana) the repo
documents a pinned `sqld` boundary in `docs/SQLD.md`; transactions,
authentication, limits, and maintenance remain host responsibilities. For
HTTP ingestion and query APIs compatible with Prometheus/VictoriaMetrics,
VictoriaLogs, and Jaeger/OTLP, use TimelessMetrics, TimelessLogs, and
TimelessTraces (or the Rust data-plane services in TimelessStack).

## More documentation in the repository

- `docs/GUIDE.md` — the user's guide for SQL users
- `docs/SQL_API_REFERENCE.md` — canonical module, schema, command, batch, and
  compatibility contracts
- `docs/QUERIES.md` — query cookbook (metrics SQL, LogsQL patterns, PromQL)
- `docs/ARTIFACTS.md` — release status and native archive installation
- `docs/COMPATIBILITY.md` — version pairing and capability floors
- `docs/UPGRADE.md` — upgrading stores between releases
- `docs/DBHEALTH.md` — the `dbhealth` companion extension
- `docs/SQLD.md` — network SQL boundary
