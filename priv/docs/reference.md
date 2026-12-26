---
title: Reference
description: Ports, defaults, time units, environment variables, SQL cheat sheet, repository index, and links for the whole Timeless family.
section: Reference
order: 10
---

# Reference

## Default ports

| Port | Service |
|---|---|
| 8428 | TimelessMetrics HTTP API |
| 9428 | TimelessLogs HTTP API |
| 10428 | TimelessTraces HTTP API (OTLP + Jaeger query) |
| 5556 | TimelessUI in TimelessStack |
| 4000 | Phoenix dev server (this site) |
| 5880 | Phoenix production container (this site) |

## Time units and formats

| Signal | SQL unit | LibSQL API | Retention example (`prune:<ts>`) |
|---|---|---|---|
| Metrics | seconds | seconds | `unixepoch() - 30*86400` |
| Logs | milliseconds | microseconds | `(unixepoch() - 7*86400) * 1000` |
| Traces | nanoseconds | nanoseconds | `(unixepoch() - 72*3600) * 1000000000` |

Human time formats accepted by CLI tools (`--at`, `--since`, `--until`):
`now`, `-15m`, `-1d`, `14:30`, `"2026-09-29 14:30"`, ISO 8601 with offset, or
epoch seconds.

Durations in `timeless_beam_acct` recordings and options: `30s`, `15m`, `1h`,
`1d`.

## Default retention

| Package | Defaults |
|---|---|
| `timeless_metrics` (article/site) | raw 14 days, daily 365 days |
| `timeless_metrics` (library) | raw 7 days (`604_800` s), daily 365 days (`31_536_000` s) |
| `timeless_logs` (library) | 7 days in site config; stack default 90 days, 2 GB max |
| `timeless_traces` (library) | 7 days in site config; stack default 90 days, 1 GB max |
| `timeless_stack` | metrics raw 90d, daily 365d; logs 90d / 2 GB; traces 90d / 1 GB |
| `timeless-acct` | samples 7d, rollups `5m@30d,1h@180d`, logs 30d, spans 30d, 2 GB store limit |

## Environment variables

### This website

| Variable | Default | Meaning |
|---|---|---|
| `PORT` | `4000` dev, `5880` prod | HTTP listen port |
| `PHX_HOST` | `timelessmetrics.com` | Public host for URL generation and TLS redirects |
| `PHX_IP` | `0.0.0.0` prod | Bind address |
| `SECRET_KEY_BASE` | required in prod | Phoenix secret key base |
| `OBSERVABILITY_DATA_DIR` | `priv/observability` | Base dir for metrics/logs/spans subdirectories |
| `DEMO_TRAFFIC` | `true` | Set `false` to disable synthetic demo requests |

### TimelessMetrics

| Variable | Default | Meaning |
|---|---|---|
| `TIMELESS_PORT` | `8428` | Container HTTP port |

### TimelessStack

| Variable | Meaning |
|---|---|
| `SECRET_KEY_BASE` | Required by the Phoenix UI |
| `TIMELESS_METRICS_INDEX_CACHE` | Bound the metrics index cache (e.g. `64MB`) |
| `LOGS_RETENTION_AGE` / `LOGS_RETENTION_SIZE` | Override log retention (seconds / bytes) |
| `TRACES_RETENTION_AGE` / `TRACES_RETENTION_SIZE` | Override trace retention |
| `TIMELESS_DATA_PLANE` | Defaults to `rust` in the stack |

### Timeless-acct

| Variable | Default | Meaning |
|---|---|---|
| `TIMELESS_ACCT_DATA` | `~/.local/share/timeless-acct` or `/var/lib/timeless-acct` | Store directory |
| `TIMELESS_ACCT_HOST` | hostname | Host name recorded |
| `TIMELESS_ACCT_METRICS_URL` | `http://127.0.0.1:8428` | Plane for `--sink http` |
| `TIMELESS_ACCT_LOGS_URL` | `http://127.0.0.1:9428` | Logs plane |
| `TIMELESS_ACCT_TRACES_URL` | `http://127.0.0.1:10428` | Traces plane |

## SQL cheat sheet

```sql
.load ./libtimeless_ext

-- CREATE
CREATE VIRTUAL TABLE metrics USING timeless_metrics;
CREATE VIRTUAL TABLE logs USING timeless_logs(index_keys='service,host,status');
CREATE VIRTUAL TABLE traces USING timeless_traces;

-- INSERT (timestamp units: metrics s, logs ms, traces ns)
INSERT INTO metrics(name, ts, value, labels) VALUES ('cpu', 1753000000, 42.5, '{"host":"web1"}');
INSERT INTO logs(ts, level, message, metadata)
  VALUES (1753000000123, 'error', 'timeout', '{"service":"api","status":"504"}');
INSERT INTO traces(trace_id, span_id, name, service, start_ts, duration_ns)
  VALUES ('4bf92f3577b34da6a3ce929d0e0e4736', '00f067aa0ba902b7', 'GET /', 'api',
          1753000000000000000, 8500000);

-- COMMANDS
INSERT INTO logs(logs) VALUES ('flush');
INSERT INTO logs(logs) VALUES ('optimize');
INSERT INTO metrics(metrics) VALUES ('compact');
INSERT INTO metrics(metrics) VALUES ('prune:' || (unixepoch() - 30*86400));

-- QUERY (accelerated predicates shown)
SELECT ts, value FROM metrics WHERE name = 'cpu' AND ts BETWEEN :a AND :b;
SELECT ts, level, message FROM logs WHERE service = 'api' AND level = 'error' AND ts > :t;
SELECT hex(span_id), name, duration_ns FROM traces WHERE trace_id = x'...' ORDER BY start_ts;
```

Vocabularies:

- `level`: `debug`, `info`, `notice`, `warning`, `error`, `critical`, `alert`, `emergency`
- `kind`: `internal`, `server`, `client`, `producer`, `consumer`
- `status`: `unset`, `ok`, `error`

## HTTP surface summary

### TimelessMetrics (`:8428`)

Ingest: `POST /api/v1/import`, `POST /api/v1/import/prometheus`.

Query: `GET /api/v1/query`, `GET /api/v1/query_range`, `GET /prometheus/api/v1/query_range`,
`GET /api/v1/export`.

Discovery/admin: `GET /api/v1/label/__name__/values`,
`GET /api/v1/label/:name/values?metric=...`, `GET /api/v1/series?metric=...`,
`GET/POST /api/v1/metadata`, `POST/GET /api/v1/annotations`,
`DELETE /api/v1/annotations/:id`, `POST/GET /api/v1/alerts`,
`DELETE /api/v1/alerts/:id`.

UI: `GET /` (built-in dashboard), `GET /chart` (SVG chart), `GET /health`.

### TimelessLogs (`:9428`)

`GET /health`, `POST /insert/jsonline`, `GET /select/logsql/query`,
`GET /select/logsql/stats`, `GET /api/v1/flush`, `POST /api/v1/backup`.

### TimelessTraces (`:10428`)

`POST /insert/opentelemetry/v1/traces`, `GET /select/jaeger/api/services`,
`GET /select/jaeger/api/services/:service/operations`,
`GET /select/jaeger/api/traces`, `GET /select/jaeger/api/traces/:trace_id`,
`GET /health`, `GET /api/v1/flush`, `POST /api/v1/backup`.

## Repositories

| Project | Repository |
|---|---|
| timeless-sqlite | https://github.com/TimelessMetrics/timeless-sqlite |
| timeless_metrics | https://github.com/TimelessMetrics/timeless_metrics |
| timeless_logs | https://github.com/TimelessMetrics/timeless_logs |
| timeless_traces | https://github.com/TimelessMetrics/timeless_traces |
| timeless_phoenix | https://github.com/TimelessMetrics/timeless_phoenix |
| timeless_metrics_dashboard | https://github.com/TimelessMetrics/timeless_metrics_dashboard |
| timeless_logs_dashboard | https://github.com/TimelessMetrics/timeless_logs_dashboard |
| timeless_traces_dashboard | https://github.com/TimelessMetrics/timeless_traces_dashboard |
| timeless_canvas | https://github.com/TimelessMetrics/timeless_canvas |
| timeless_ui | https://github.com/TimelessMetrics/timeless_ui |
| timeless_stack | https://github.com/TimelessMetrics/timeless_stack |
| timeless-acct | https://github.com/TimelessMetrics/timeless-acct |
| timeless_beam_acct | https://github.com/TimelessMetrics/timeless_beam_acct |
| timeless_linux | https://github.com/TimelessMetrics/timeless_linux |

## Compressed telemetry at a glance

| Data set | Rows | Raw | Stored | Ratio |
|---|---:|---:|---:|---:|
| Metrics | 29,196,288 samples | 467 MB | 24.7 MB | 18.9× |
| Logs | 5,000,000 entries | 542 MB | 36.2 MB | 15.0× |
| Traces | 2,880,684 spans | 719 MB | 55.8 MB | 12.9× |
| **Total** | **37.1M rows** | **1728 MB** | **117 MB** | **14.8×** |

Stored bytes count compressed data blocks only; indexes, WAL, and SQLite page
overhead are excluded.
