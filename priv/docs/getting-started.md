---
title: Getting started
description: Run Timeless in five minutes — stock sqlite3, an Elixir script, a Phoenix app, the container stack, or the accounting tools.
section: Start Here
order: 20
repo: https://github.com/TimelessMetrics/timeless-sqlite
---

# Getting started

Pick the path that matches what you are building. Every path stores data in the
same timeless-sqlite format.

## 1. Stock SQLite (fastest)

You need a SQLite CLI that can load extensions and the `libtimeless_ext`
shared library. On macOS, install a real `sqlite3` with `brew install sqlite`;
Apple's `/usr/bin/sqlite3` refuses to load extensions.

```bash
git clone https://github.com/TimelessMetrics/timeless-sqlite
cd timeless-sqlite
cargo build --release -p timeless-ext
# produces target/release/libtimeless_ext.so (.dylib on macOS)

sqlite3 telemetry.db
```

Inside the session:

```sql
.load ./target/release/libtimeless_ext

CREATE VIRTUAL TABLE metrics USING timeless_metrics;
CREATE VIRTUAL TABLE logs USING timeless_logs(index_keys='service,host,status');
CREATE VIRTUAL TABLE traces USING timeless_traces;

INSERT INTO metrics(name, ts, value, labels) VALUES
  ('cpu_usage', 1753000000, 42.5, '{"host":"web1"}'),
  ('cpu_usage', 1753000015, 43.1, '{"host":"web1"}');

INSERT INTO logs(ts, level, message, metadata) VALUES
  (1753000000123, 'info', 'request completed',
   '{"service":"web","host":"web1","status":"200"}');

INSERT INTO traces(trace_id, span_id, name, service, kind, status, start_ts, duration_ns)
VALUES ('4bf92f3577b34da6a3ce929d0e0e4736', '00f067aa0ba902b7',
        'GET /checkout', 'web', 'server', 'ok',
        1753000000123000000, 8500000);

INSERT INTO logs(logs) VALUES ('flush');
INSERT INTO traces(traces) VALUES ('flush');

SELECT ts, value FROM metrics WHERE name = 'cpu_usage' ORDER BY ts;
SELECT ts, level, message FROM logs WHERE service = 'web' AND level = 'info';
SELECT hex(span_id), name, duration_ns FROM traces;
```

The [timeless-sqlite guide](/docs/libsql) covers the full column schemas,
indexing choices, maintenance commands, and compression reports. Watch the
recorded terminal tour in [Asciinema examples](/examples).

## 2. Embedded in Elixir

Add the packages you need:

```elixir
def deps do
  [
    {:timeless_metrics, "~> 6.6"},
    {:timeless_logs, "~> 1.11"},
    {:timeless_traces, "~> 1.11"}
  ]
end
```

Start a metrics store in your supervision tree:

```elixir
children = [
  {TimelessMetrics, name: :metrics, data_dir: "priv/metrics"}
]
```

Write and query:

```elixir
TimelessMetrics.write(:metrics, "cpu_usage", %{"host" => "web-1"}, 73.2)

{:ok, points} =
  TimelessMetrics.query(:metrics, "cpu_usage", %{"host" => "web-1"},
    from: System.os_time(:second) - 3600)

{:ok, buckets} =
  TimelessMetrics.query_aggregate(:metrics, "cpu_usage", %{"host" => "web-1"},
    from: System.os_time(:second) - 3600,
    bucket: :minute,
    aggregate: :avg)
```

For logs, `timeless_logs` installs itself as a `:logger` handler once it is
configured/started; for traces, `timeless_traces` plugs in as the OpenTelemetry
exporter. The guides for each package show the exact configuration:

- [timeless_metrics](/docs/metrics)
- [timeless_logs](/docs/logs)
- [timeless_traces](/docs/traces)

## 3. Phoenix in one dependency

```bash
mix igniter.install timeless_phoenix
```

Or manually add the dependency and two lines:

```elixir
# mix.exs
{:timeless_phoenix, "~> 2.0"}
```

```elixir
# application.ex
children = [
  # ...
  {TimelessPhoenix, data_dir: "priv/observability"}
]
```

```elixir
# router.ex
import TimelessPhoenix.Router

scope "/" do
  pipe_through :browser
  timeless_phoenix_dashboard "/dashboard"
end
```

Visit `http://localhost:4000/dashboard`. You get the standard LiveDashboard
home with historical charts, plus **Timeless**, **Logs**, and **Traces** pages
backed by persistent stores.

See [timeless_phoenix](/docs/phoenix) and [Dashboards](/docs/dashboards) for
all options, the demo traffic generator, identity conventions, and production
deployment.

## 4. The all-in-one container

```bash
podman pull ghcr.io/awksedgreep/timeless-stack:latest

podman run -d --name timeless-stack \
  -e SECRET_KEY_BASE="$(openssl rand -base64 64)" \
  -p 5556:5556 -p 8428:8428 -p 9428:9428 -p 10428:10428 \
  -v timeless_data:/data \
  ghcr.io/awksedgreep/timeless-stack:latest
```

| Port | Service |
|---|---|
| 5556 | TimelessUI |
| 8428 | TimelessMetrics HTTP |
| 9428 | TimelessLogs HTTP |
| 10428 | TimelessTraces HTTP |

See [timeless_stack](/docs/stack) for volume notes, health checks, and
production configuration.

## 5. Linux & BEAM accounting

Linux host accounting:

```bash
sudo dist/install.sh        # installs the service and starts recording
timeless-acct check         # see what it can observe
timeless-acct once          # two readings, printed
timeless-acct watch         # rewind through what was recorded
```

BEAM node accounting:

```bash
# In the node's application dependencies or mix igniter.install
# then in an IEx shell on the node:
iex> TimelessBeamAcct.check()
iex> TimelessBeamAcct.top(app: "my_app")
iex> TimelessBeamAcct.exits(failed: true)
```

Or attach to an already-running node from another terminal:

```bash
mix timeless_beam_acct.check  app@host --cookie secret
mix timeless_beam_acct.attach app@host --cookie secret --sink http
mix timeless_beam_acct.top    app@host --cookie secret
mix timeless_beam_acct.detach app@host --cookie secret
```

See [Linux accounting](/docs/acct-linux) and [BEAM accounting](/docs/acct-beam).

## Where to go next

- [Concepts](/docs/concepts) — how the storage model, retention, rollups, and
  compression work across the family.
- [timeless-sqlite](/docs/libsql) — the SQL extension underneath everything.
- [Asciinema examples](/examples) — recordings of every feature in a real
  terminal.
- [Reference](/docs/reference) — ports, time units, defaults, environment
  variables, and project index.
