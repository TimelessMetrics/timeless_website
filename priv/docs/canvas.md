---
title: Canvas & TimelessUI
description: The embeddable LiveView dashboard canvas and the full TimelessUI application — drag-and-drop graphs, timeline scrubbing, scrape targets, and network polling.
section: Phoenix Suite
order: 30
repo: https://github.com/TimelessMetrics/timeless_canvas
---

# Canvas & TimelessUI

## timeless_canvas

**Dashboard canvas builder for Elixir.**

`timeless_canvas` is an embeddable LiveView SVG canvas:

- Pan and zoom, drag elements, marquee selection.
- Per-user cut/paste that survives navigating between canvases.
- Live-updating graph elements.
- A timeline scrubber for rewinding time.
- An alerts section for metric-selecting elements when an alert-capable backend
  is configured.
- Optional `top_n` ranking of a metric's groups, and combined range queries
  across every series a graph's labels match.

Data access goes through the `TimelessCanvas.DataSource` behaviour with a
bounded discovery contract (`:filter`/`:limit`), so the host application decides
where metrics come from. Two optional callbacks — `metric_range/6` and
`top_series/5` — combine across series; exporting them is what offers those
features in the UI. Alert creation, rule status, history, and acknowledgement
are exposed through the optional `TimelessCanvas.AlertSource` callbacks; the
alert backend owns rule storage and the evaluation schedule (the canvas never
starts a second evaluator that could duplicate notifications).

### Install

The package is not on Hex; add it from GitHub:

```elixir
def deps do
  [
    {:timeless_canvas, github: "TimelessMetrics/timeless_canvas", branch: "main"}
  ]
end
```

Mount it in your router:

```elixir
# lib/my_app_web/router.ex
import TimelessCanvas.Router

scope "/" do
  pipe_through [:browser, :require_authenticated_user]
  live_canvas("/canvas", on_mount: [{MyAppWeb.UserAuth, :require_authenticated}])
end
```

### JavaScript hooks

TimelessCanvas ships three LiveView hooks that must be registered on your
`LiveSocket`:

```js
import { CanvasHook, TimelineSlider, CanvasDebugCopy } from "../deps/timeless_canvas/assets/js"

const liveSocket = new LiveSocket("/live", Socket, {
  params: { _csrf_token: csrfToken },
  hooks: { Canvas: CanvasHook, TimelineSlider, CanvasDebugCopy },
})
```

| Registered name | Export | Used by |
|---|---|---|
| `Canvas` | `CanvasHook` | the canvas SVG (pan/zoom/drag/selection/graphs) |
| `TimelineSlider` | `TimelineSlider` | the timeline scrubber |
| `CanvasDebugCopy` | `CanvasDebugCopy` | the "Copy SVG" toolbar button |

Import the stylesheet in your CSS:

```css
@import "../../deps/timeless_canvas/assets/css/timeless_canvas.css";
```

Times are written on the browser's clock. The hook tells the server the
browser's time zone and UTC offset. With a time zone database configured
(`config :elixir, :time_zone_database, Tz.TimeZoneDatabase`), that zone is used;
otherwise the opening UTC offset is used for the page.

### Window semantics

When an element sets no `window`, the backend decides how far back a sample
still counts as "the present". Two or three times the sampling interval is
right. A store's own default is often five minutes, which with series sampled
every ten seconds would count a process for five minutes after it ended. See
the repository README and CHANGELOG for each release line.

## timeless_ui

**Real-time metrics visualization and network monitoring** — a complete Phoenix
LiveView application built on the canvas.

Features:

- **Canvas editor** (`/canvas`) — drag-and-drop dashboard builder with
  live-updating graph elements.
- **Scrape targets** — configure Prometheus-compatible scrape endpoints with
  per-target reported health.
- **Poller** — network monitoring over ICMP ping, SNMP (get/walk/bulkwalk with
  table support), Prometheus scrape, and MikroTik REST, with cron-based
  scheduling, bounded-concurrency dispatch, and CRUD for hosts, requests, and
  schedules.
- **Observability** — admin-only LiveDashboard at `/admin/observability`
  carrying Timeless logs and traces pages, including streaming live tails, read
  through the Rust data-plane clients.
- **Accounts & administration** — authenticated sessions with login rate
  limiting and lockout, forced password change, admin user management, and an
  admin API for data-plane status/retry, Ed25519 key rotation/revocation, auth
  policies, and token issuance/revocation.

### Getting started

```bash
mix setup          # install deps, create DB, build assets
mix phx.server     # http://localhost:4000
```

### Poller

The poller is disabled by default. Enable it in config:

```elixir
config :timeless_ui, :poller, enabled: true
```

ICMP ping needs raw socket access (`CAP_NET_RAW` on Linux). Recommended
one-time setup:

```bash
sudo setcap cap_net_raw=ep $(elixir -e 'IO.puts :os.find_executable("beam.smp")')
```

Or run under `sudo` for development. Without raw socket permissions ICMP pings
warn and fail while the rest of the app works.

Poller pages:

- `/poller` — live scheduler and dispatcher stats
- `/poller/hosts` — hosts to poll, organized in groups
- `/poller/requests` — polling templates (ICMP, SNMP get/walk/bulkwalk,
  Prometheus scrape, MikroTik REST)
- `/poller/schedules` — cron expressions matching host and request groups

The scheduler ticks every minute, evaluates cron expressions, resolves
host × request combinations, and enqueues jobs to a bounded-concurrency
dispatcher. Samples go through the configured metrics writer — embedded
TimelessMetrics by default; TimelessStack routes them to the Rust metrics data
plane.

| Key | Default | Description |
|---|---|---|
| `:enabled` | `false` | Start the poller supervisor |
| `:max_concurrency` | `50` | Max concurrent polling jobs |
| `:max_queue` | `2000` | Max queued jobs |
| `:max_jobs_per_tick` | `2000` | Max jobs per scheduler tick |
| `:jitter_ms` | `30000` | Dispatch jitter |
| `:icmp_timeout_ms` | `1000` | ICMP timeout |
| `:icmp_count` | `1` | Pings per host |
| `:metrics_store` | `:timeless_metrics` | Metrics writer store |

### Data plane

In production the stack starts three signal-specific Rust OS processes for
metrics, logs, and traces. Each exclusively owns its libSQL database; Phoenix
owns sessions, auth, tenancy, canvas, dashboards, poller policy, and UI state.
See [TimelessStack](/docs/stack) and the repository docs for the Rust data
plane ownership and operations details.
