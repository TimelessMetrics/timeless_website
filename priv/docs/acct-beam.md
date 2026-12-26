---
title: timeless_beam_acct (BEAM)
description: Process accounting history for a running BEAM node — VM metrics, per-application and per-group series, every exit, job trees as spans, recordings, and terminal/LiveDashboard viewing.
section: Accounting
order: 20
repo: https://github.com/TimelessMetrics/timeless_beam_acct
docs_url: https://hexdocs.pm/timeless_beam_acct
---

# timeless_beam_acct

**Process accounting history for a running BEAM, in Timeless.**

What `timeless-acct` is to a Linux host, this is to a node. It records six
things:

- what **sar** would record of a node: schedulers, run queues, memory,
  garbage collection, I/O, ETS tables, connections to other nodes, and how near
  the node is to its limits;
- a set of series for every **application**, and for every **group** of
  processes that are the same thing, under a name that outlives a restart;
- a set of series for every **process** that someone gave a name or that is
  large;
- an **accounting record for every process that ends**, however briefly it
  lived, with what it was and why it ended;
- a **trace for every job**: each request, each task, as the tree of processes
  it was;
- what **the VM remarks on**: a garbage collection that took long, a queue
  that grew long.

It stores them in Timeless so they can be put on a Timeless Canvas, and it can
be watched where it is with a terminal viewer using the same timeline as
`timeless-acct watch`.

{{cast:acct-beam}}

## Requirements

Elixir 1.18 or later on OTP 26 or later. Exit accounting needs OTP 27 or later;
what the VM remarks on needs OTP 28 or later. On older VMs the collector runs
without those. The collector has no dependencies when it runs; Igniter is
optional for installation.

## Quick start

### In an application

```bash
mix igniter.install timeless_beam_acct
```

This adds the recordings page to LiveDashboard with where the planes are, and
**starts no collector**. Nothing is collected until a recording is started from
the page, with `mix timeless_beam_acct.record`, or with `stop_after:` in code.
A recording ends by itself.

A collector that runs with the application until stopped must be asked for
explicitly:

```bash
mix igniter.install timeless_beam_acct --always-on
mix igniter.install timeless_beam_acct --always-on --sink timeless
```

`--sink` is `http` (default), `timeless`, or `stdout`. With `--sink timeless`
the collector is placed among the application's children after the stores it
writes to. A collector left running indefinitely is not light on the planes;
a recording is the intended way to run it.

Or by hand:

```elixir
# mix.exs
{:timeless_beam_acct, "~> 0.4"}
```

```elixir
# among the children of a supervisor
{TimelessBeamAcct, sink: :http}
```

or without code changes:

```elixir
# config/runtime.exs
config :timeless_beam_acct, start: true, sink: :http
```

Nothing is collected unless one of those is present. A collector asks the VM
for word of every process that starts and ends, which a node should not start
doing just because a package was added.

### Check what the node allows

```elixir
iex> TimelessBeamAcct.check()
```

`check` reports whether trace sessions are available, whether the VM is
reporting exits and remarks, process iterator/dictionary availability,
scheduler wall time, microstate accounting, process limits, what the collector
is doing, sink write counts, and whether the metrics, logs, and traces planes
are answering.

### Turning it off

```elixir
config :timeless_beam_acct, start: false   # app-configured collector
TimelessBeamAcct.stop()                    # in a running node
mix timeless_beam_acct.detach app@ohm --cookie secret   # detached collector
```

Stopping accounts what ended since the last sweep, sends what the sink has
waiting, ends the trace session, and restores VM statistics to their previous
state.

## In a node that is already running

You can put a collector into a running node from a terminal. Nothing is
installed and nothing restarts: the collector's modules are sent to the node
and loaded, and detaching removes them.

```bash
mix timeless_beam_acct.check  app@ohm --cookie secret
mix timeless_beam_acct.attach app@ohm --cookie secret --sink http
mix timeless_beam_acct.top    app@ohm --cookie secret
mix timeless_beam_acct.exits  app@ohm --cookie secret --since -15m --failed
mix timeless_beam_acct.trees  app@ohm --cookie secret --failed
mix timeless_beam_acct.detach app@ohm --cookie secret
```

The node must have Elixir no older than the Elixir/OTP running the task. The
repository's `examples/busy_node.exs` is a node to try it on.

```bash
elixir --sname busy --cookie busy examples/busy_node.exs
```

Then from another terminal use `busy@<hostname>`.

## Recordings

A collector runs while something is being looked for and then stops. A
**recording** ends by itself:

```bash
mix timeless_beam_acct.record app@ohm --cookie secret --for 1h --sink http
mix timeless_beam_acct.record app@ohm --start-at 01:55 --for 90m
mix timeless_beam_acct.record app@ohm --extend 30m
mix timeless_beam_acct.record app@ohm --stop
mix timeless_beam_acct.recordings --logs-url http://127.0.0.1:9428
mix timeless_beam_acct.watch --recording bfca9934 \
  --metrics-url http://127.0.0.1:8428 --logs-url http://127.0.0.1:9428 \
  --traces-url http://127.0.0.1:10428
```

`--for` defaults to an hour, a day at most unless `--max-recording` says more.
The timer is in the node: it ends whether or not anyone is still connected, and
flushes what it holds. `--start-at` begins later in the node's local time (a
passed time of day means tomorrow; `+30m` means in half an hour); until then
the collector waits and reads nothing. It writes a recording record at start
and end, which `recordings` lists and `watch --recording` opens. In code,
pass `stop_after: "1h"` among a collector's options.

## Looking at a node

From an IEx shell on the node (reads the collector's in-memory history and
the last records/spans):

```elixir
TimelessBeamAcct.top()                                    # as of last sweep
TimelessBeamAcct.top(sort: :memory, n: 10)
TimelessBeamAcct.top(app: "my_app", sort: :queue)
TimelessBeamAcct.exits(since: "-15m", status: "killed")
TimelessBeamAcct.exits(since: "09:00", group: "MyApp.Worker")
TimelessBeamAcct.exits(since: "-1h", app: "my_app", failed: true)
TimelessBeamAcct.exits(since: "-1h", summary: true)       # by group, like sa(8)
TimelessBeamAcct.exits(since: "-1h", summary: true, by: :app)
TimelessBeamAcct.exits(kind: "long_gc")                   # remarks
TimelessBeamAcct.trees(since: "-5m")                      # jobs as trees
TimelessBeamAcct.trees(group: "MyApp.Report.build/2", failed: true)
TimelessBeamAcct.status()
```

From a terminal (works against another node or the planes): `mix
timeless_beam_acct.top`, `.exits`, `.trees`, `.check`, `.watch`.

Times: `now`, `-90s`, `-15m`, `-2h`, `-1d`, `14:30`, a date-time, epoch
seconds, or a `DateTime`. `top`, `exits`, and `trees` read the last sweep and
the collector's in-memory history (last 2000 records and spans by default) or
the planes.

### Terminal watch

```bash
mix timeless_beam_acct.watch app@ohm --cookie secret
mix timeless_beam_acct.watch app@ohm --at "2026-09-29 03:12" --view jobs
mix timeless_beam_acct.watch --metrics-url http://127.0.0.1:8428 --node app@ohm
```

Same screen and keys as `timeless-acct watch`: four views of a moment (groups,
processes, jobs, exits), a timeline with marks where processes raised or were
killed, the selected row's last ten minutes underneath, and keys for stepping
(`←`/`→` 10s, `,`/`.` 1m, `<`/`>` 10m, `[`/`]` 1h, `{`/`}` 1d, `l` live,
`t` go to time, `m` jump to exit/job, `-`/`+` timeline span, `tab`/`1-4`
views, `s` sort, `/` filter, `enter` open, `?` help, `q` quit).

## LiveDashboard page

Add the recordings page to LiveDashboard in one of three ways:

```elixir
# Beside an existing dashboard
live_dashboard "/dashboard",
  metrics: MyAppWeb.Telemetry,
  additional_pages: [beam: TimelessBeamAcct.Dashboard.Page]
```

```elixir
# Its own dashboard
import TimelessBeamAcct.Dashboard.Router

scope "/" do
  pipe_through :browser
  timeless_beam_acct_dashboard "/beam"
end
```

Or let `mix timeless_beam_acct.install` / `mix igniter.install
timeless_beam_acct` add it to the existing LiveDashboard. An application with
both `timeless_phoenix` 2.0.4+ and `timeless_beam_acct` gets the page on
TimelessPhoenix's dashboard automatically.

The page shows the recording running in the node (with progress, **Stop**, and
**+1 hour**), the recordings the logs plane holds, and an opened recording with
the timeline, groups, processes, jobs, exits, and ten-minute graphs. The page
is compiled only when `phoenix_live_dashboard` and `phoenix_live_view` are
present.

Configure where the planes are (read when the page is):

```elixir
# config/runtime.exs
config :timeless_beam_acct, :dashboard,
  metrics_url: System.get_env("TIMELESS_METRICS_URL", "http://127.0.0.1:8428"),
  logs_url: System.get_env("TIMELESS_LOGS_URL", "http://127.0.0.1:9428"),
  traces_url: System.get_env("TIMELESS_TRACES_URL", "http://127.0.0.1:10428"),
  token: System.get_env("TIMELESS_TOKEN")
```

Or per plane: `metrics_token:`, `logs_token:`, `traces_token:`.

**Securing it:** anyone who can open the page can record any connected node,
extend or stop recordings, and read process/group names, registered names,
applications, and exit reasons (which can include values held by a failing
process). The page has no read-only switch; restrict access in your router, or
keep it inside a dev-only scope, as with the rest of LiveDashboard.

## What is recorded

Every series carries `host` and `node`.

- **Node (`beam_vm_*`)**: scheduler utilization per scheduler and total, dirty
  CPU/IO utilization, CPU%, run queues, reductions and context switches per
  second, spawns/exits, GC count and reclaimed bytes, I/O, memory breakdown
  (total, processes, system, atom, binary, code, ETS), persistent terms,
  process/port/atom/ETS counts and percentages of limits, microstate accounting
  (with `msacc: true`), uptime.
- **ETS (`beam_ets_*`)**: memory, objects, table count per table name (largest
  names reported, rest as `other`).
- **Distribution (`beam_dist_*`)**: node count, per-peer in/out bytes per
  second and queue bytes.
- **Applications and groups (`beam_app_*`, `beam_group_*`)**: work, memory,
  processes, queues, spawns/exits.
- **Processes (`beam_proc_*`)**: for named or large processes.
- **Collector (`beam_acct_*`)**: its own cost.
- **Accounting records**: every process that ends (subject to `:records`:
  `:all`, `:abnormal`, `:none`), with PID, app, group, registered name, status
  (normal, timeout, error, killed, …), elapsed, reductions, peak memory, and
  initial call / description.
- **Remarks**: long GCs, long message queues, and other things the VM remarks
  on (OTP 28+).
- **Traces**: a span for each process that ends and a trace per job — the tree
  of processes a request or task spawned.

## Options

| Option | Default | Meaning |
|---|---|---|
| `:sink` | `:http` | `:http`, `:timeless`, `:stdout`, `:forward`, or a module |
| `:host` / `:node` | hostname / node name | Names recorded |
| `:interval` | `10` seconds | Node reading interval |
| `:process_interval` | `10` seconds | Process sweep interval |
| `:sweep_budget` | `0.1` | Share of one scheduler a sweep may take |
| `:min_age` | `30` seconds | Age before a process gets its own series |
| `:max_processes` / `:max_groups` | `200` / `200` | Named process/group limits |
| `:exits` | `true` | Ask the VM for process exits |
| `:descriptions` | `true` | Initial call / process labels |
| `:records` | `:all` | Which exits get records: `:all`, `:abnormal`, `:none` |
| `:max_records` | `5000` | Records kept per tick |
| `:traces` | `true` | Keep a span per exit |
| `:trace_max_age` | `"1h"` | How long after job start a process joins its trace |
| `:anomalies` | `true` | Record VM remarks (OTP 28+) |
| `:token` / `:metrics_token` / `:logs_token` / `:traces_token` | | Plane auth |
| `:backlog` | `360` | Ticks kept while a plane is unreachable |

Durations accept seconds or strings like `"90s"`, `"15m"`, `"1h"`.

## Sinks and planes

- `:http` sends to the Timeless planes: metrics via Prometheus remote-write
  format to 8428, records/logs to 9428, spans/traces to 10428. If a plane is
  unreachable the collector keeps up to an hour of ticks and sends them in
  order when it returns; one plane being down does not block the others.
- `:timeless` writes into embedded Timeless stores in the same node.
- `:stdout` prints readings for debugging.
- Planes started with `TIMELESS_AUTH_MODE=required` need per-signal tokens
  minted by `timeless-authctl token mint --signal metrics|logs|traces`.

## Cost

A collector asks the VM for word of every process that starts and ends, and
sweeps processes on an interval with a bounded budget (`sweep_budget`, default
10% of one scheduler). A recording is the intended way to run it: it ends by
itself and flushes cleanly. Leaving a collector running for days accumulates
per-process series in the planes.

## See also

- Repository README sections: "What the VM lets a collector see", "What is
  recorded", "Looking", "Watching a node in a terminal", "Cost", "Options",
  "What is not here yet".
- [timeless-acct guide](/docs/acct-linux) — the Linux-side counterpart.
- [Dashboards](/docs/dashboards) — LiveDashboard integration.
