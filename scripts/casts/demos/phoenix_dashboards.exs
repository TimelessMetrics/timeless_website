require Logger
require OpenTelemetry.Tracer, as: Tracer

store = TimelessPhoenix.store_name(:default)

TimelessMetrics.write(store, "demo_requests_total", %{"route" => "/docs"}, 42.0)
TimelessMetrics.write(store, "demo_requests_total", %{"route" => "/examples"}, 17.0)

Logger.error("dashboard demo error", service: "timeless_website", status: "500")

Tracer.with_span "demo.render_docs",
  attributes: %{"service.name" => "timeless_website", "http.route" => "/docs"} do
  Process.sleep(25)
end

Process.sleep(600)
TimelessLogs.flush()
TimelessTraces.flush()

Process.sleep(900)
IO.puts("\n\e[1;34m== Dashboard data available to the public pages ==\e[0m\n")
Process.sleep(900)

IO.puts(
  "Default metrics exposed to LiveDashboard: #{length(TimelessWebsiteWeb.Telemetry.metrics())}"
)

Process.sleep(900)

{:ok, metrics} = TimelessMetrics.list_metrics(store)
IO.puts("Stored metrics: #{inspect(metrics)}")
Process.sleep(1100)

IO.inspect(TimelessMetrics.latest(store, "demo_requests_total", %{"route" => "/docs"}),
  label: "latest demo_requests_total{route=/docs}"
)

Process.sleep(1100)

{:ok, logs} = TimelessLogs.query(level: :error, limit: 1)
IO.puts("Latest error log: #{inspect(hd(logs.entries).message)}")
Process.sleep(1100)

IO.inspect(TimelessTraces.services(), label: "trace services")
Process.sleep(1100)

{:ok, spans} = TimelessTraces.query(attributes: %{"service.name" => "timeless_website"}, limit: 5)
IO.puts("Stored spans for timeless_website: #{spans.total}")
Process.sleep(1100)

{:ok, stats} = TimelessTraces.stats()
IO.inspect(%{entries: stats.total_entries, bytes: stats.disk_size}, label: "trace store stats")
Process.sleep(1200)

IO.puts(
  "\nDashboard pages: /dashboard/home  /dashboard/timeless  /dashboard/logs  /dashboard/traces"
)
