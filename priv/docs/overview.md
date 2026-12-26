---
title: Overview
description: The Timeless family — one SQLite/libSQL extension for compressed telemetry, an embedded Elixir and Phoenix stack, and accounting history for Linux and the BEAM.
section: Start Here
order: 10
repo: https://github.com/TimelessMetrics/timeless-sqlite
---

# Timeless

> "I found it ironic that the first thing you do to time series data is squash the
> timestamp. That's how the name Timeless was born." — Mark Cotner

Timeless is a family of observability tools built around one foundation: **the
SQLite/libSQL extension [`timeless-sqlite`](https://github.com/TimelessMetrics/timeless-sqlite)**.
It adds compressed, indexed telemetry tables to the database file you already
have. No server, no daemon, and no sidecar are required for the SQLite path.

Everything else in the family either wraps that storage for a particular runtime
(Elixir, Phoenix, the BEAM, the Linux kernel) or presents it in a dashboard.

## The core idea

One loadable extension registers three virtual table types:

| Table type | Stores | Timestamp unit | Compression on realistic data |
|---|---|---|---|
| `timeless_metrics` | numeric time series | seconds | ~18.9× |
| `timeless_logs` | structured log entries | milliseconds | ~15.0× |
| `timeless_traces` | OpenTelemetry spans | nanoseconds | ~12.9× |

You create tables with ordinary SQL:

```sql
.load ./libtimeless_ext

CREATE VIRTUAL TABLE metrics USING timeless_metrics;
CREATE VIRTUAL TABLE logs USING timeless_logs(index_keys='service,host,status');
CREATE VIRTUAL TABLE traces USING timeless_traces(
  attribute_indexes='[{"scope":"span","path":"/http.method"}]'
);
```

Then you insert rows and query them with SQL. Values, labels, block indexes,
rollups, and maintenance metadata all live inside the same `.db` file, so the
host keeps its normal transactions, WAL, backups, and libSQL replication.

## How the family fits together

### SQLite & libSQL

- **`timeless-sqlite`** — the loadable SQLite extension and the SQL contract.
  Metrics, logs, traces, compression, maintenance commands, and a Rust HTTP
  data-plane/server for network access.
- **`timeless_metrics`** — Elixir embedded time-series database on the libSQL
  engine: writes, aggregates, rollups, retention, alerting, annotations,
  scraping, forecasting, anomaly detection, charts, Prometheus/VictoriaMetrics
  HTTP APIs.
- **`timeless_logs`** — Elixir `:logger` capture, compressed/indexed log
  storage, query and streaming APIs, live subscriptions, VictoriaLogs-style
  HTTP API.
- **`timeless_traces`** — Elixir OpenTelemetry span exporter and storage,
  trace lookup, service/operation discovery, live subscriptions, OTLP and
  Jaeger-compatible HTTP APIs.

### Phoenix Suite

- **`timeless_phoenix`** — the one-dependency, one-child-spec, one-router-macro
  package that mounts persistent metrics, logs, and traces into Phoenix
  LiveDashboard.
- **`timeless_metrics_dashboard`**, **`timeless_logs_dashboard`**,
  **`timeless_traces_dashboard`** — the individual LiveDashboard pages and
  telemetry reporter.
- **`timeless_canvas`** — an embeddable LiveView SVG dashboard canvas with
  pan/zoom, selection, timeline scrubbing, and alerts.
- **`timeless_ui`** — a full Phoenix LiveView application: canvas editor,
  scrape targets, ICMP/SNMP/Prometheus/MikroTik poller, admin pages.
- **`timeless_stack`** — an all-in-one container that runs metrics, logs,
  traces, and the UI together with the Rust data plane.

### Accounting

- **`timeless-acct`** — Linux host and process accounting: sar-style system
  metrics, per-unit and per-process series, an accounting record for every
  process that ends, and a span for every job. Includes a terminal viewer that
  rewinds.
- **`timeless_beam_acct`** — the same idea for a running BEAM node: VM stats,
  per-application and per-group series, exit records, job trees as traces,
  recordings, and LiveDashboard integration.
- **`timeless_linux`** — a planned local-first embedded `sar` for Linux. It is
  currently in the design phase; see its guide for scope and status.

## Which piece should I start with?

| If you want… | Start with |
|---|---|
| Compressed telemetry inside an existing SQLite/libSQL database | [timeless-sqlite](/docs/libsql) |
| Embedded metrics in an Elixir application | [timeless_metrics](/docs/metrics) |
| Persistent logs from `Logger` | [timeless_logs](/docs/logs) |
| OpenTelemetry spans stored locally | [timeless_traces](/docs/traces) |
| Metrics, logs, and traces in Phoenix LiveDashboard | [timeless_phoenix](/docs/phoenix) |
| A single deployable observability server | [timeless_stack](/docs/stack) |
| Host-level Linux performance history | [timeless-acct](/docs/acct-linux) |
| BEAM process accounting and job traces | [timeless_beam_acct](/docs/acct-beam) |

## This website

This site is a Phoenix application that uses the stack it documents:

- It runs `timeless_phoenix` with embedded metrics, logs, and traces.
- Every page view, log line, and demo request is captured into those stores.
- The public LiveDashboard is mounted at `/dashboard`, with the built-in
  historical charts and the Timeless metrics, logs, and traces pages.
- A small demo traffic generator makes real HTTP requests through the Phoenix
  pipeline so the dashboard always has recent data to show.

You can read how it is wired up in the [Phoenix guide](/docs/phoenix) and
[dashboards guide](/docs/dashboards).
