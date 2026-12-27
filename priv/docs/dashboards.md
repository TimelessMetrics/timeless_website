---
title: Dashboards
description: Timeless LiveDashboard pages for metrics, logs, and traces — search, live tail, waterfalls, stats, backups, and the example served by this website.
section: Phoenix Suite
order: 20
repo: https://github.com/TimelessMetrics/timeless_metrics_dashboard
---

# Dashboards

The Phoenix Suite ships three LiveDashboard page plugins plus telemetry
reporters. `timeless_phoenix` mounts all of them for you; this guide covers what
each page does, how to install one on its own, and how this site serves its
public example dashboard.

{{cast:phoenix-dashboards}}

## Timeless metrics dashboard

Package: `timeless_metrics_dashboard` · repo:
[TimelessMetrics/timeless_metrics_dashboard](https://github.com/TimelessMetrics/timeless_metrics_dashboard)

Phoenix LiveDashboard's built-in charts show real-time metrics that reset on
every page load. This package bridges the gap: a telemetry reporter captures
events into TimelessMetrics, and the dashboard page shows persistent historical
charts, alert visibility, backup controls, and compression stats.

Features:

- Historical charts for every default VM/Phoenix metric through
  `metrics_history/3`.
- Timeless page listing stored metrics with current values, interactive
  time-series charts, compression statistics (ratio, block counts, storage
  size), and backup/download via the download plug.
- Built-in `DefaultMetrics` (VM, Phoenix, Ecto, LiveView, Timeless engine).

### Install

```bash
mix igniter.install timeless_metrics_dashboard
```

That adds `{TimelessMetricsDashboard, data_dir: "priv/timeless_metrics"}`, the
import, `timeless_metrics_dashboard "/dashboard"` in the browser scope, and the
formatter update. Manual setup:

```elixir
# mix.exs
{:timeless_metrics, "~> 6.6"},
{:timeless_metrics_dashboard, "~> 0.4"}
```

```elixir
# supervision tree
children = [
  {TimelessMetricsDashboard, data_dir: "priv/timeless_metrics"}
]
```

```elixir
# router
import TimelessMetricsDashboard.Router

scope "/" do
  pipe_through :browser
  timeless_metrics_dashboard "/dashboard"
end
```

## Logs dashboard

Package: `timeless_logs_dashboard` · repo:
[TimelessMetrics/timeless_logs_dashboard](https://github.com/TimelessMetrics/timeless_logs_dashboard)

A LiveDashboard page for browsing TimelessLogs with three tabs:

- **Search** — query logs with level, message, and metadata filters, a visible
  time-range control, and pagination.
- **Stats** — entries, total size, storage mode and engine, raw and compressed
  blocks, durable compression ratio (raw ingested bytes vs stored data-block
  bytes) with storage efficiency, and oldest/newest timestamps.
- **Live Tail** — real-time streaming of new entries; trace IDs link through to
  the traces dashboard.

Install:

```bash
mix igniter.install timeless_logs_dashboard
# or: mix igniter.install timeless_logs_dashboard --storage memory
```

Manual setup adds:

```elixir
config :timeless_logs, data_dir: "priv/timeless_logs"
```

```elixir
import TimelessLogsDashboard.Router

scope "/" do
  pipe_through :browser
  timeless_logs_dashboard "/dashboard"
end
```

## Traces dashboard

Package: `timeless_traces_dashboard` · repo:
[TimelessMetrics/timeless_traces_dashboard](https://github.com/TimelessMetrics/timeless_traces_dashboard)

A LiveDashboard page for TimelessTraces with four tabs:

- **Search** — spans by name, service, kind, and status, with a time-range
  control and pagination.
- **Traces** — look up every span in a trace by trace ID with a waterfall
  visualization.
- **Stats** — spans, total size, storage mode and engine, raw and compressed
  blocks, durable compression ratio, storage efficiency, oldest/newest.
- **Live Tail** — real-time streaming of new spans.

Install:

```bash
mix igniter.install timeless_traces_dashboard
```

Manual setup:

```elixir
config :timeless_traces, data_dir: "priv/timeless_traces"
config :opentelemetry, traces_exporter: {TimelessTraces.Exporter, []}
```

```elixir
import TimelessTracesDashboard.Router

scope "/" do
  pipe_through :browser
  timeless_traces_dashboard "/dashboard"
end
```

## Mounting pages selectively

`TimelessPhoenix.dashboard_pages/1` returns all available pages. To mount only
some, list them manually:

```elixir
import Phoenix.LiveDashboard.Router

forward "/timeless/downloads", TimelessMetricsDashboard.DownloadPlug,
  store: :tp_default_timeless

live_dashboard "/dashboard",
  metrics: MyApp.Telemetry,
  metrics_history: {TimelessPhoenix, :metrics_history, []},
  additional_pages: [
    timeless: {TimelessMetricsDashboard.Page,
      store: :tp_default_timeless, download_path: "/timeless/downloads"},
    logs: TimelessLogsDashboard.Page,
    traces: TimelessTracesDashboard.Page
  ]
```

## The interpretation rule for compression

Stats pages report **durable compression ratio**: raw ingested bytes compared
with stored data-block bytes. They never include indexes, WAL, or whole-file
bytes in the ratio. Index size and file size are shown separately so the
numbers stay honest. On older servers where only codec input/output is known,
the UI labels it as codec ratio rather than pretending it is durable ratio.

## This website as the worked example

This site is a normal Phoenix application (`TimelessWebsite`) running
`timeless_phoenix`:

```elixir
# lib/timeless_website/application.ex
children = [
  TimelessWebsiteWeb.Telemetry,
  {TimelessPhoenix,
   data_dir: observability_data_dir,
   timeless: [raw_retention_seconds: 14 * 86_400, daily_retention_seconds: 365 * 86_400],
   timeless_logs: [retention_max_age: 7 * 86_400],
   timeless_traces: [retention_max_age: 7 * 86_400]},
  # ...
  TimelessWebsite.DemoTraffic,
  TimelessWebsiteWeb.Endpoint
]
```

```elixir
# lib/timeless_website_web/router.ex
timeless_phoenix_dashboard "/dashboard",
  metrics: TimelessWebsiteWeb.Telemetry,
  live_dashboard: [allow_destructive_actions: false]
```

Key details:

- **Public and read-only** — the dashboard is open to everyone, with
  destructive LiveDashboard actions disabled.
- **Telemetry module** — `TimelessWebsiteWeb.Telemetry.metrics/0` returns
  `TimelessPhoenix.DefaultMetrics.all()`, and a `telemetry_poller` runs with the
  default VM measurements.
- **Demo traffic** — `TimelessWebsite.DemoTraffic` sends a real HTTP request to
  the internal-only `/internal/demo` endpoint every two seconds with weighted
  kinds (`ok`, `created`, `slow`, `not_found`, `error`). The reverse proxy
  rejects public `/api/demo` and `/internal/demo` requests, the controller
  requires a random per-boot token sent only by the generator, and access
  logging is suppressed for that route. The controller logs with structured
  metadata and returns the matching status; OpenTelemetry Phoenix
  instrumentation creates spans; Phoenix endpoint telemetry feeds metrics.
- **Real site traffic** — documentation, examples, and this dashboard itself
  also produce logs, spans, and metrics.
- **Storage** — three libSQL databases under `OBSERVABILITY_DATA_DIR`
  (`metrics/`, `logs/`, `spans/`), mounted as a persistent volume in the
  container deployment.

Open `/dashboard` to see the home charts with history, plus the Timeless,
Logs, and Traces pages.
