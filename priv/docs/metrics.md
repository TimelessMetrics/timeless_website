---
title: TimelessMetrics
description: Embedded time-series database for Elixir — writes, queries, rollups, alerting, annotations, scraping, forecasting, charts, and Prometheus-compatible APIs.
section: SQLite & libSQL
order: 20
repo: https://github.com/awksedgreep/timeless_metrics
docs_url: https://hexdocs.pm/timeless_metrics
---

# TimelessMetrics

**Embedded time-series database for Elixir with a Rust-native hot path.**

TimelessMetrics stores persistent time-series data in a single libSQL
database. It includes built-in HTTP ingest/query APIs, retention, rollups,
alerting, annotations, scraping, SVG charts, forecasting, anomaly detection,
and Prometheus/VictoriaMetrics compatibility.

It runs as a library inside your Elixir application, as a local service with
the included HTTP server, or in memory-only mode for tests.

The default engine is `:libsql` — the `timeless-libsql` SQLite extension
stores time-series blocks, the series catalog, rollups, and admin data in one
`metrics.db` file. Public Elixir and HTTP APIs stay the same.

{{cast:metrics-embedded}}

## Install and start

```elixir
def deps do
  [
    {:timeless_metrics, "~> 6.6"}
  ]
end
```

```elixir
children = [
  {TimelessMetrics, name: :metrics, data_dir: "/var/lib/metrics"}
]
```

Every API call references the store by name. To expose the HTTP API:

```elixir
children = [
  {TimelessMetrics, name: :metrics, data_dir: "/var/lib/metrics"},
  {TimelessMetrics.HTTP, store: :metrics, port: 8428}
]
```

## Store options

| Option | Default | Meaning |
|---|---|---|
| `:name` | required | Store name used in all API calls |
| `:data_dir` | `"data"` | Directory for the libSQL database (`metrics.db`) |
| `:mode` | `:disk` | `:disk` persists; `:memory` is ephemeral |
| `:schema` | `TimelessMetrics.Schema.default()` | Rollup tier configuration |
| `:raw_retention_seconds` | `604_800` (7d) | Raw point retention |
| `:daily_retention_seconds` | `31_536_000` (365d) | Daily rollup retention |
| `:ingest_workers` | `max(schedulers/4, 2)` | HTTP ingest queue workers |
| `:alert_interval` | `60_000` ms | Alert evaluation interval |
| `:self_monitor` | `true` | Internal self-monitoring metrics |
| `:self_monitor_labels` | `%{}` | Labels applied to self-monitoring metrics |
| `:scraping` | `true` | Enable Prometheus scraping |
| `:engine` | `:libsql` | `:libsql`, explicit `:rust` rollback, or legacy |
| `:reader_pool_size` | `max(schedulers/2, 2)` | Read-only SQLite connections |

## Writing data

```elixir
# single point
TimelessMetrics.write(:metrics, "cpu_usage", %{"host" => "web-1"}, 73.2)

# explicit unix-second timestamp
TimelessMetrics.write(:metrics, "cpu_usage", %{"host" => "web-1"}, 74.1,
  timestamp: 1_700_000_060)

# batch — {metric, labels, value} or {metric, labels, value, timestamp}
TimelessMetrics.write_batch(:metrics, [
  {"cpu_usage", %{"host" => "web-1"}, 73.2},
  {"cpu_usage", %{"host" => "web-2"}, 81.0},
  {"mem_usage", %{"host" => "web-1"}, 4_200_000, 1_700_000_000}
])
```

### Text series

String values use RLE + zstd compression — useful for values that rarely change
(firmware versions, interface descriptions, `sysDescr`). The text-series helpers
are part of the compatibility surface: on `engine: :libsql` the current release
routes them through the numeric encoder, so prefer numeric series there unless
you are on the legacy block engine.

```elixir
TimelessMetrics.write_text(:metrics, "sysDescr", %{"host" => "router1"}, "Cisco IOS 15.2")

TimelessMetrics.write_text_batch(:metrics, [
  {"ifDescr", %{"host" => "sw1", "ifIndex" => "1"}, "GigabitEthernet0/0"},
  {"ifDescr", %{"host" => "sw1", "ifIndex" => "2"}, "FastEthernet0/1"}
])

{:ok, points} = TimelessMetrics.query_text(:metrics, "sysDescr", %{"host" => "router1"},
  from: now - 86_400, to: now)
{:ok, results} = TimelessMetrics.query_text_multi(:metrics, "ifDescr", %{"host" => "sw1"},
  from: now - 3600)
{:ok, {ts, value}} = TimelessMetrics.latest_text(:metrics, "sysDescr", %{"host" => "router1"})
```

## Querying data

```elixir
now = System.os_time(:second)

# raw points for one series
{:ok, points} =
  TimelessMetrics.query(:metrics, "cpu_usage", %{"host" => "web-1"},
    from: now - 3600, to: now)

# multi-series (partial label filter; %{} matches all series)
{:ok, results} =
  TimelessMetrics.query_multi(:metrics, "cpu_usage", %{"region" => "us-east"},
    from: now - 7200, to: now)

# latest value
{:ok, {ts, value}} =
  TimelessMetrics.latest(:metrics, "cpu_usage", %{"host" => "web-1"})

# bucketed aggregates
{:ok, buckets} =
  TimelessMetrics.query_aggregate(:metrics, "cpu_usage", %{"host" => "web-1"},
    from: now - 86_400, to: now,
    bucket: {300, :seconds},
    aggregate: :avg)

# multi-series aggregate
{:ok, results} =
  TimelessMetrics.query_aggregate_multi(:metrics, "cpu_usage", %{},
    from: now - 86_400, to: now, bucket: :hour, aggregate: :max)
```

Bucket sizes: `:minute`, `:hour`, `:day`, or `{n, :seconds}`.
Aggregates: `:avg`, `:min`, `:max`, `:sum`, `:count`, `:first`, `:last`,
`:rate`.

### Tiers and discovery

```elixir
{:ok, rows} = TimelessMetrics.query_tier(:metrics, :hourly, "cpu_usage",
  %{"host" => "web-1"}, from: now - 86_400, to: now)

{:ok, names} = TimelessMetrics.list_metrics(:metrics)
{:ok, series} = TimelessMetrics.list_series(:metrics, "cpu_usage")
{:ok, hosts} = TimelessMetrics.label_values(:metrics, "cpu_usage", "host")
```

## HTTP API

Start the server as shown above. Optional `bearer_token` enables bearer auth.

### Ingest and export

```bash
# VictoriaMetrics JSON line format (timestamps in milliseconds)
curl -X POST http://localhost:8428/api/v1/import -d \
  '{"metric":{"__name__":"cpu_usage","host":"web-1"},"values":[73.2],"timestamps":[1700000000000]}'

# Prometheus text format
curl -X POST http://localhost:8428/api/v1/import/prometheus -d \
  'cpu_usage{host="web-1"} 73.2'

# export raw points (timestamps in milliseconds, like the import format)
curl 'http://localhost:8428/api/v1/export?metric=cpu_usage&host=web-1&from=-1h'
```

### Query

```bash
curl 'http://localhost:8428/api/v1/query?metric=cpu_usage&host=web-1'
curl 'http://localhost:8428/api/v1/query_range?metric=cpu_usage&host=web-1&from=-1h&step=60'
curl 'http://localhost:8428/prometheus/api/v1/query_range?query=cpu_usage&start=-1h&step=60'
```

`/api/v1/import` and `/api/v1/export` use millisecond timestamps (VictoriaMetrics
JSON line convention); Prometheus text import also uses milliseconds. Query
responses report unix seconds. Relative `from`/`start` values accept `-1h`,
`-30m`, `-7d`.

Discovery endpoints: `/api/v1/label/__name__/values`,
`/api/v1/label/:name/values?metric=...`, `/api/v1/series?metric=...`.
Metadata: `POST/GET /api/v1/metadata?metric=...`.

### Operations

`GET /health`, `GET /` (built-in HTML dashboard), `GET /chart` (SVG chart).

{{cast:metrics-http}}

## Alerting

Rules evaluate over a lookback window on a schedule (or manually):

```elixir
{:ok, rule_id} =
  TimelessMetrics.create_alert(:metrics,
    name: "High CPU",
    metric: "cpu_usage",
    labels: %{"host" => "web-1"},
    condition: :above,      # :above | :below
    threshold: 90.0,
    duration: 300,          # seconds breaching before firing
    aggregate: :avg,        # :avg | :min | :max | :sum | :last
    webhook_url: "http://localhost:4000/hooks/alerts"
  )

{:ok, rules} = TimelessMetrics.list_alerts(:metrics)
:ok = TimelessMetrics.delete_alert(:metrics, rule_id)
TimelessMetrics.evaluate_alerts(:metrics)
```

Each listed rule includes current per-series state (`firing`, `pending`, `ok`,
or `no_data`), `triggered_at`, and `last_value`. Webhooks receive JSON with
the rule, series labels, value, threshold, and state.

HTTP: `POST /api/v1/alerts`, `GET /api/v1/alerts`,
`DELETE /api/v1/alerts/:id`.

{{cast:metrics-alerts}}

## Annotations

Mark deployments, incidents, and maintenance windows on charts:

```elixir
{:ok, id} =
  TimelessMetrics.annotate(:metrics, System.os_time(:second), "Deploy v2.3.1",
    description: "Rolled out new caching layer",
    tags: ["deploy", "backend"])

{:ok, annotations} = TimelessMetrics.annotations(:metrics, now - 86_400, now)
{:ok, deploys} = TimelessMetrics.annotations(:metrics, now - 86_400, now, tags: ["deploy"])
:ok = TimelessMetrics.delete_annotation(:metrics, id)
```

HTTP: `POST /api/v1/annotations`, `GET /api/v1/annotations`,
`DELETE /api/v1/annotations/:id`. Charts overlay annotations automatically when
requested.

## Charts and embedding

```html
<img src="http://localhost:8428/chart?metric=cpu_usage&host=web-1&from=-6h&theme=dark" />
```

The `/chart` endpoint returns SVG with configurable metric, labels, time range,
step/aggregation, width/height, theme, forecast, anomaly overlay, and title.
It also supports programmatic SVG generation from Elixir without the HTTP
server. The built-in dashboard at `/` shows all metrics with auto-refresh.

Query parameters include `metric`, label filters (`host=...`), `from`, `to`,
`step`, `agg`, `width`, `height`, `title`, `theme`, `forecast`, `anomalies`, and
`annotations`.

## Forecasting and anomaly detection

```elixir
# forecast 6 hours ahead from 24 hours of 5-minute data
{:ok, results} =
  TimelessMetrics.forecast(:metrics, "cpu_usage", %{"host" => "web-1"},
    from: now - 86_400,
    horizon: 21_600,
    bucket: {300, :seconds},
    aggregate: :avg)

# sensitivity: :low | :medium | :high
{:ok, analysis} =
  TimelessMetrics.detect_anomalies(:metrics, "cpu_usage", %{"host" => "web-1"},
    from: now - 86_400,
    bucket: {300, :seconds},
    sensitivity: :medium)
```

Forecast results include `data` (history) and `forecast` (predicted points).
It auto-detects seasonal periods and accepts custom seasonal configuration.
Anomaly results score each bucket against the expected value; `anomaly: true`
flags outliers. Both are available over HTTP and as chart overlays.

{{cast:metrics-forecasting}}

## Scraping

TimelessMetrics can pull Prometheus-format endpoints on a schedule:

```elixir
scraper = :metrics_scraper

{:ok, id} = TimelessMetrics.Scraper.add_target(scraper, %{
  "job_name" => "my_app",
  "address" => "localhost:4000",
  "metrics_path" => "/metrics",
  "scrape_interval" => 30
})

{:ok, targets} = TimelessMetrics.Scraper.list_targets(scraper)
{:ok, target} = TimelessMetrics.Scraper.get_target(scraper, id)
:ok = TimelessMetrics.Scraper.update_target(scraper, id, %{"scrape_interval" => 15})
:ok = TimelessMetrics.Scraper.delete_target(scraper, id)
```

Targets support relabeling and metric relabel configs, report health and last
scrape/error, and can be managed over HTTP. Disable the subsystem with
`scraping: false`.

## Grafana and PromQL

TimelessMetrics is Grafana-compatible via Prometheus data source. The PromQL
subset covers simple selectors, regex label matching, range functions, outer
aggregations with `by`/`without`, threshold filtering, multi-metric
`__name__` regex, negative matching, variable discovery queries, and
annotation queries. Point Grafana at `http://host:8428` (optionally with a
bearer token) and use `/prometheus/api/v1/query_range`.

## Elixir API conventions

- Data and admin ops return `{:ok, value}` or `{:error, reason}`.
- Commands return `:ok` (or `{:error, reason}`).
- Bounded reads/writes/maintenance return `{:error, :timeout}` on deadline;
  stopped stores return `{:error, :unavailable}`.
- Invalid required options and calls before startup raise.

See the repository `docs/API.md`, `docs/configuration.md`,
`docs/operations.md`, `docs/alerting.md`, `docs/annotations.md`,
`docs/charts.md`, `docs/forecasting.md`, `docs/scraping.md`, and
`docs/grafana.md` for the complete reference, plus the User's Guide livebook.
