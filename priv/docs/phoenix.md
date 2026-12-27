---
title: timeless_phoenix
description: One dependency, one child spec, one router macro — persistent metrics, logs, and traces in Phoenix LiveDashboard.
section: Phoenix Suite
order: 10
repo: https://github.com/TimelessMetrics/timeless_phoenix
docs_url: https://hexdocs.pm/timeless_phoenix
---

# timeless_phoenix

**Unified observability for Phoenix: persistent metrics, logs, and traces in
LiveDashboard.**

One dep, one child_spec, one router macro gives you:

- **Metrics** — TimelessMetrics stores telemetry metrics that survive restarts.
- **Logs** — TimelessLogs captures and indexes Elixir Logger output.
- **Traces** — TimelessTraces stores OpenTelemetry spans.
- **Dashboard** — all three as LiveDashboard pages, plus built-in charts with
  history.

It composes `timeless_metrics`, `timeless_logs`, `timeless_traces`, the three
`*_dashboard` packages, `opentelemetry_phoenix`, `opentelemetry_bandit`, and
`phoenix_live_dashboard`.

## Install

### With Igniter (recommended)

```bash
mix archive.install hex igniter_new
mix igniter.install timeless_phoenix
```

To keep Igniter in the project instead of the archive, add
`{:igniter, "~> 0.6", only: [:dev, :test], runtime: false}` first, then run
`mix igniter.install timeless_phoenix`.

The installer adds the dependency, starts the supervisor, configures the OTel
exporter, imports the router macro, mounts the dashboard, and removes the
default `live_dashboard` route to avoid a `live_session` conflict.

Memory-only logs/traces for development or CI:

```bash
mix igniter.install timeless_phoenix --storage memory
```

Memory mode explicitly selects the deprecated in-memory log/trace engines;
metrics still persist to disk.

### Manual install

```elixir
# mix.exs
{:timeless_phoenix, "~> 2.0"}
```

```elixir
# lib/my_app/application.ex
children = [
  # ...
  {TimelessPhoenix, data_dir: "priv/observability"}
]
```

```elixir
# lib/my_app_web/router.ex
import TimelessPhoenix.Router

scope "/" do
  pipe_through :browser
  timeless_phoenix_dashboard "/dashboard"
end
```

Remove any existing `live_dashboard "/dashboard"` route (usually in a
`dev_routes` block) to avoid a `live_session` conflict.

Visit `http://localhost:4000/dashboard`.

## Child spec options

| Option | Default | Meaning |
|---|---|---|
| `:data_dir` | required | Base directory; creates `metrics/`, `logs/`, `spans/` |
| `:name` | `:default` | Instance name used for metrics/process naming |
| `:metrics` | `TimelessPhoenix.DefaultMetrics.all()` | Telemetry.Metrics list for the reporter |
| `:timeless` | `[]` | Extra options forwarded to TimelessMetrics |
| `:timeless_logs` | `[]` | App env overrides for TimelessLogs |
| `:timeless_traces` | `[]` | App env overrides for TimelessTraces |
| `:reporter` | `[]` | Extra options for the metrics reporter |

TimelessPhoenix explicitly configures all three embedded stores on the libSQL
engine with the bundled `timeless_sqlite_ext` extension. Default retention in
the supervisor is 7 days raw metrics / 90 days daily, 7 days logs, 7 days
traces unless overridden. This site overrides raw metrics to 14 days and daily
to 365 days.

The embedded Elixir engines no longer serve their own HTTP APIs in 2.0; the Rust
signal services own network APIs against the same on-disk format. Do not pass
`:http`.

## Router macro

```elixir
timeless_phoenix_dashboard "/dashboard"
```

This mounts:

1. TimelessMetricsDashboard's download plug at `/timeless/downloads`
2. LiveDashboard at `/dashboard` with:
   - `metrics_history: {TimelessPhoenix, :metrics_history, [name]}`
   - additional pages: `:timeless` (metrics), `:logs`, `:traces`
   - optionally `:beam` when `timeless_beam_acct` is available

Options: `name:`, `metrics:`, `download_path:`,
`live_dashboard: [allow_destructive_actions: false, ...]`.

If `timeless_beam_acct` is among your dependencies, the macro also adds its
recordings page to LiveDashboard automatically (or pass `beam_acct: true/false`
to `TimelessPhoenix.dashboard_pages/1` when building pages manually).

### Manual LiveDashboard setup

```elixir
import Phoenix.LiveDashboard.Router

forward "/timeless/downloads", TimelessMetricsDashboard.DownloadPlug,
  store: :tp_default_timeless

live_dashboard "/dashboard",
  metrics: MyApp.Telemetry,
  metrics_history: {TimelessPhoenix, :metrics_history, []},
  additional_pages: TimelessPhoenix.dashboard_pages()
```

## Default metrics

`TimelessPhoenix.DefaultMetrics.all/0` aggregates VM metrics, Phoenix
endpoint/router metrics, LiveView metrics, Timeless engine metrics,
log-stream flush/retention metrics, and span-stream flush/retention metrics.
The reporter stores all of them into TimelessMetrics, which is why the
LiveDashboard home charts show history from before you opened the page.

`TimelessPhoenix.metrics_history/3` is the callback LiveDashboard uses; it
delegates to `TimelessMetricsDashboard.metrics_history/3` for the instance's
store (`:tp_<name>_timeless`).

## Identity conventions

TimelessPhoenix enriches Phoenix-originated logs and spans with standard
service and host identity fields so they line up with other OpenTelemetry
producers:

- Logs include canonical `service.name` and `host.name`, plus convenience
  aliases `service` and `host`.
- Request-scoped logs include `trace_id` and `span_id`.
- Phoenix request spans are tagged with `service.name` and `host.name`.
- Existing `config :opentelemetry, :resource` values are preserved; missing
  fields are filled in.

Resolution prefers existing OTel resource config, then environment/runtime
values: `OTEL_SERVICE_NAME`, `HOSTNAME`, release name, node name,
`:inet.gethostname/0`.

## Verify a running node

```elixir
TimelessPhoenix.doctor()
```

`doctor/1` verifies libSQL engine flags, extension handshake, legacy-store
conversion status, and data presence for all three signals. It prints a report
and returns `{verdict, report}` with `:ok | :warn | :error`.

{{cast:phoenix-doctor}}

## Demo traffic

`timeless_phoenix` includes an Igniter task that generates a module simulating
real application activity:

```bash
mix timeless_phoenix.gen_demo          # interval 2000ms
mix timeless_phoenix.gen_demo --interval 200
```

It adds `MyApp.DemoTraffic` and a `Task.Supervisor` to the supervision tree.
Every interval it spawns 3–6 tasks simulating HTTP requests, DB queries,
background jobs, cache operations, warnings (every 5 ticks), and errors (every
12 ticks). Requests create OpenTelemetry spans, emit telemetry, and log with
structured metadata so all three dashboard pages fill up.

For this website, `TimelessWebsite.DemoTraffic` takes a different approach: it
sends real HTTP requests to `/internal/demo`, exercising the full Phoenix
pipeline so endpoint telemetry, spans, and logs are produced by actual
requests. That route is internal-only: the reverse proxy blocks `/api/demo`
and `/internal/demo` publicly, the controller requires a random per-boot token
sent by the generator, and access logging is suppressed for the route.
Disable it with `DEMO_TRAFFIC=false`.

## Production

- Give the app a persistent directory for `:data_dir` (`OBSERVABILITY_DATA_DIR`
  on this site) and back it up like any SQLite/libSQL database.
- Consider `allow_destructive_actions: false` on the public LiveDashboard if it
  is not behind auth.
- For multiple nodes or network telemetry APIs, run the Rust data plane
  services against shared stores or use TimelessStack.
- Origin and HTTPS are handled by the endpoint config (this site uses Caddy in
  front of Bandit).

## See also

- [Dashboards](/docs/dashboards) — what each LiveDashboard page shows and how
  to mount them individually.
- [TimelessMetrics](/docs/metrics), [TimelessLogs](/docs/logs),
  [TimelessTraces](/docs/traces) — the engines underneath.
- Repository docs: `docs/getting_started.md`, `docs/configuration.md`,
  `docs/architecture.md`, `docs/dashboard.md`, `docs/metrics.md`,
  `docs/demo_traffic.md`, `docs/production.md`, `livebook/demo.livemd`.
