defmodule TimelessWebsite.Casts do
  @moduledoc """
  Metadata for the asciinema recordings shipped with the site.

  The `.cast` files live in `priv/static/casts/`. Each entry names the guide
  that walks through the same feature so recordings and docs stay in sync.
  """

  @casts [
    %{
      id: "libsql-tour",
      title: "One SQLite file, three telemetry tables",
      description:
        "Load libtimeless_ext into stock sqlite3, create the metrics, logs, and traces virtual tables, insert rows, and read them back.",
      category: "SQLite core",
      doc: "libsql"
    },
    %{
      id: "libsql-compression",
      title: "Compression report and storage accounting",
      description:
        "Seed a realistic fleet with the demo generator, then read storage stats: row counts, stored bytes, and compression input/output counters.",
      category: "SQLite core",
      doc: "libsql"
    },
    %{
      id: "libsql-housekeeping",
      title: "Flush, optimize, compact, and prune",
      description:
        "Use the hidden command column to flush buffers, merge small chunks, recompress blocks, and apply retention.",
      category: "SQLite core",
      doc: "libsql"
    },
    %{
      id: "metrics-embedded",
      title: "TimelessMetrics embedded in Elixir",
      description:
        "Start a store, write a batch, read raw points, query 1-minute averages, latest values, and series metadata.",
      category: "Metrics",
      doc: "metrics"
    },
    %{
      id: "metrics-http",
      title: "Prometheus-compatible HTTP ingest and query",
      description:
        "Start TimelessMetrics.HTTP, push Prometheus text and JSON line data, then query_range and export raw points.",
      category: "Metrics",
      doc: "metrics"
    },
    %{
      id: "metrics-alerts",
      title: "Alert rules, evaluation, and annotations",
      description:
        "Create threshold rules, write breaching data, evaluate alerts, and record deployment annotations on the timeline.",
      category: "Metrics",
      doc: "metrics"
    },
    %{
      id: "metrics-forecasting",
      title: "Forecasting and anomaly detection",
      description:
        "Ask TimelessMetrics for a seasonal forecast and a sensitivity-scored anomaly analysis over a synthetic series.",
      category: "Metrics",
      doc: "metrics"
    },
    %{
      id: "logs-embedded",
      title: "TimelessLogs: capture, query, stream, and subscribe",
      description:
        "Logger output is captured as a :logger handler. Query by level and metadata, stream lazily, and watch new entries in real time.",
      category: "Logs",
      doc: "logs"
    },
    %{
      id: "logs-http",
      title: "VictoriaLogs-compatible HTTP API",
      description:
        "Ingest NDJSON with /insert/jsonline, query through /select/logsql/query, and read storage stats.",
      category: "Logs",
      doc: "logs"
    },
    %{
      id: "traces-embedded",
      title: "TimelessTraces: OpenTelemetry spans in Elixir",
      description:
        "Receive spans from the OTel SDK, query by service and status, reassemble a trace, and read compression stats.",
      category: "Traces",
      doc: "traces"
    },
    %{
      id: "traces-http",
      title: "OTLP JSON ingest and Jaeger-compatible HTTP queries",
      description:
        "Mount TimelessTraces.HTTP, post an OTLP JSON span, flush, then query services and a trace through the Jaeger-compatible endpoints.",
      category: "Traces",
      doc: "traces"
    },
    %{
      id: "traces-subscriptions",
      title: "Live tail for spans",
      description:
        "Subscribe to filtered span streams while a traced operation runs, and print spans as they arrive.",
      category: "Traces",
      doc: "traces"
    },
    %{
      id: "phoenix-doctor",
      title: "timeless_phoenix in a Phoenix app",
      description:
        "Inspect the mounted dashboard routes and verify the embedded libSQL stores with TimelessPhoenix.doctor/0.",
      category: "Phoenix",
      doc: "phoenix"
    },
    %{
      id: "phoenix-dashboards",
      title: "Dashboards: metrics history, logs, and traces",
      description:
        "Read what the LiveDashboard pages read: historical metric charts, searchable logs, trace waterfalls, and engine statistics.",
      category: "Phoenix",
      doc: "dashboards"
    },
    %{
      id: "stack-overview",
      title: "TimelessStack: all-in-one container surface",
      description:
        "Inspect the published TimelessStack image: version, base, exposed ports (5556, 8428, 9428, 10428), entrypoint, and the service/health map.",
      category: "Phoenix",
      doc: "stack"
    },
    %{
      id: "acct-linux-once",
      title: "timeless-acct: what this host lets it see",
      description:
        "Run check and once to inspect privileges, enabled probes, kernel readings, and the sar-style values it would store.",
      category: "Accounting",
      doc: "acct-linux"
    },
    %{
      id: "acct-linux-record",
      title: "timeless-acct: record, then query top, exits, and trees",
      description:
        "Collect into a local store while short-lived processes run, then inspect a past moment, exited processes, and job process trees.",
      category: "Accounting",
      doc: "acct-linux"
    },
    %{
      id: "acct-linux-watch",
      title: "timeless-acct: rewind with watch",
      description:
        "Open the full-screen watch UI on a recorded store: navigate units, processes, jobs, and exits, step through time, go live, show slices, and re-sort.",
      category: "Accounting",
      doc: "acct-linux"
    },
    %{
      id: "acct-beam",
      title: "timeless_beam_acct: accounting for a BEAM node",
      description:
        "Run a live BEAM node with a collector while tasks and job trees execute, then drive the full-screen watch UI across groups, processes, jobs, exits, sorting, applications, and live refresh.",
      category: "Accounting",
      doc: "acct-beam"
    }
  ]

  def all, do: @casts
  def get(id), do: Enum.find(@casts, &(&1.id == id))
  def categories, do: @casts |> Enum.map(& &1.category) |> Enum.uniq()
  def for_doc(slug), do: Enum.filter(@casts, &(&1.doc == slug))
end
