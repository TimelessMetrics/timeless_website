defmodule TimelessWebsite.Projects do
  @moduledoc """
  The Timeless family at a glance. Drives the project map on the home page
  and the project list in the footer/docs.
  """

  @projects [
    %{
      name: "timeless-sqlite",
      tag: "core",
      category: "SQLite core",
      tagline: "Compressed metrics, logs, and traces inside SQLite or libSQL.",
      description:
        "One loadable extension adds three virtual tables — timeless_metrics, timeless_logs, timeless_traces — with compressed blocks, indexes, rollups, and maintenance commands, all in the database file you already have.",
      repo: "https://github.com/TimelessMetrics/timeless-sqlite",
      doc: "libsql",
      accent: "indigo"
    },
    %{
      name: "timeless_metrics",
      tag: "elixir · rust nif",
      category: "SQLite core",
      tagline: "Embedded time-series database for Elixir.",
      description:
        "Persistent time-series storage with a Rust-native hot path, rollups, retention, alerting, annotations, Prometheus/VictoriaMetrics APIs, scraping, charts, and forecasting.",
      repo: "https://github.com/TimelessMetrics/timeless_metrics",
      hex: "https://hexdocs.pm/timeless_metrics",
      doc: "metrics",
      accent: "indigo"
    },
    %{
      name: "timeless_logs",
      tag: "elixir",
      category: "SQLite core",
      tagline: "Embedded log compression and indexing for Elixir.",
      description:
        "Captures Elixir Logger output, compresses it with OpenZL, indexes it in SQLite for fast filtered search, and serves a VictoriaLogs-compatible HTTP API with live subscriptions.",
      repo: "https://github.com/TimelessMetrics/timeless_logs",
      hex: "https://hexdocs.pm/timeless_logs",
      doc: "logs",
      accent: "cyan"
    },
    %{
      name: "timeless_traces",
      tag: "elixir",
      category: "SQLite core",
      tagline: "Embedded OpenTelemetry span storage for Elixir.",
      description:
        "Receives spans from the OpenTelemetry Erlang SDK with no HTTP hop, compresses them into blocks, indexes trace IDs and key attributes, and serves Jaeger/OTLP-compatible HTTP query endpoints.",
      repo: "https://github.com/TimelessMetrics/timeless_traces",
      hex: "https://hexdocs.pm/timeless_traces",
      doc: "traces",
      accent: "violet"
    },
    %{
      name: "timeless_phoenix",
      tag: "phoenix",
      category: "Phoenix Suite",
      tagline: "Unified observability for Phoenix in one dependency.",
      description:
        "One child spec and one router macro mount persistent metrics, logs, and traces into LiveDashboard, with historical charts, search, waterfalls, and demo traffic generation.",
      repo: "https://github.com/TimelessMetrics/timeless_phoenix",
      hex: "https://hexdocs.pm/timeless_phoenix",
      doc: "phoenix",
      accent: "violet"
    },
    %{
      name: "timeless_metrics_dashboard",
      tag: "live_dashboard plugin",
      category: "Phoenix Suite",
      tagline: "Persistent historical metrics charts in LiveDashboard.",
      description:
        "A telemetry reporter plus LiveDashboard page with historical metric charts, alert visibility, backups, and compression statistics.",
      repo: "https://github.com/TimelessMetrics/timeless_metrics_dashboard",
      hex: "https://hexdocs.pm/timeless_metrics_dashboard",
      doc: "dashboards",
      accent: "indigo"
    },
    %{
      name: "timeless_logs_dashboard",
      tag: "live_dashboard plugin",
      category: "Phoenix Suite",
      tagline: "Search, stats, and live tail for TimelessLogs.",
      description:
        "Search logs with level, metadata, and time filters; view compression stats; stream new entries and jump from trace IDs to spans.",
      repo: "https://github.com/TimelessMetrics/timeless_logs_dashboard",
      hex: "https://hexdocs.pm/timeless_logs_dashboard",
      doc: "dashboards",
      accent: "cyan"
    },
    %{
      name: "timeless_traces_dashboard",
      tag: "live_dashboard plugin",
      category: "Phoenix Suite",
      tagline: "Trace search and waterfalls for TimelessTraces.",
      description:
        "Search spans by service, kind, status, duration, and time; inspect full traces as waterfalls and read compression statistics.",
      repo: "https://github.com/TimelessMetrics/timeless_traces_dashboard",
      hex: "https://hexdocs.pm/timeless_traces_dashboard",
      doc: "dashboards",
      accent: "violet"
    },
    %{
      name: "timeless_canvas",
      tag: "phoenix liveview",
      category: "Phoenix Suite",
      tagline: "Dashboard canvas builder for Elixir applications.",
      description:
        "Pan, zoom, drag, marquee-select, and live-update SVG graph elements, with a timeline scrubber, per-user copy/paste, and an alerts console backed by your data source.",
      repo: "https://github.com/TimelessMetrics/timeless_canvas",
      doc: "canvas",
      accent: "indigo"
    },
    %{
      name: "timeless_ui",
      tag: "phoenix app",
      category: "Phoenix Suite",
      tagline: "Real-time visualization and network monitoring.",
      description:
        "A Phoenix LiveView application combining the canvas editor, Prometheus scrape targets, scheduled ICMP/SNMP/Prometheus/MikroTik polling, and admin-only observability pages.",
      repo: "https://github.com/TimelessMetrics/timeless_ui",
      doc: "canvas",
      accent: "violet"
    },
    %{
      name: "timeless_stack",
      tag: "container",
      category: "Phoenix Suite",
      tagline: "All-in-one observability container.",
      description:
        "Bundles the metrics, logs, traces, and UI services into one deployable image: ports 8428, 9428, 10428, and 5556, backed by the Rust data plane and libSQL databases.",
      repo: "https://github.com/TimelessMetrics/timeless_stack",
      doc: "stack",
      accent: "cyan"
    },
    %{
      name: "timeless-acct",
      tag: "rust · linux",
      category: "Accounting",
      tagline: "System and process accounting history for Linux.",
      description:
        "Records what sar records, a series for every unit, a series for long-lived processes, a record for every process that ends, and a span for every job — all in timeless-sqlite, with a terminal viewer that rewinds.",
      repo: "https://github.com/TimelessMetrics/timeless-acct",
      doc: "acct-linux",
      accent: "amber"
    },
    %{
      name: "timeless_beam_acct",
      tag: "elixir · beam",
      category: "Accounting",
      tagline: "Process accounting history for a running BEAM node.",
      description:
        "Records sar-style VM stats, per-application and per-group series, every ended process, job trees as spans, and what the VM remarks on. Includes LiveDashboard recordings and the same four terminal views.",
      repo: "https://github.com/TimelessMetrics/timeless_beam_acct",
      hex: "https://hexdocs.pm/timeless_beam_acct",
      doc: "acct-beam",
      accent: "violet"
    },
    %{
      name: "timeless_linux",
      tag: "design phase",
      category: "Accounting",
      tagline: "A modern, embedded sar for Linux.",
      description:
        "A local-first system flight recorder capturing host metrics, process activity, and journald logs into an embedded Timeless database, with CLI/SQL/Canvas rewind. Currently in the design phase.",
      repo: "https://github.com/TimelessMetrics/timeless_linux",
      doc: "linux",
      accent: "amber"
    }
  ]

  def all, do: @projects
  def by_category(category), do: Enum.filter(@projects, &(&1.category == category))
  def categories, do: @projects |> Enum.map(& &1.category) |> Enum.uniq()
end
