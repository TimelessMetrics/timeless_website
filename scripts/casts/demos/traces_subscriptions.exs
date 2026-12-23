dir = Path.join(System.tmp_dir!(), "timeless-website-casts/traces-subscriptions")
File.rm_rf!(dir)
File.mkdir_p!(dir)

ext = Application.app_dir(:timeless_metrics, "priv/native/timeless_sqlite_ext.so")
Application.put_env(:timeless_traces, :engine, :libsql)
Application.put_env(:timeless_traces, :extension_path, ext)
Application.put_env(:timeless_traces, :data_dir, dir)
Application.put_env(:opentelemetry, :span_processor, :simple)
Application.put_env(:opentelemetry, :traces_exporter, {TimelessTraces.Exporter, []})
Application.put_env(:opentelemetry, :resource, %{"service.name" => "worker"})
{:ok, _} = Application.ensure_all_started(:timeless_traces)
require OpenTelemetry.Tracer, as: Tracer

IO.puts("Subscribing: TimelessTraces.subscribe(status: :error)")

{:ok, _} = TimelessTraces.subscribe(status: :error)

IO.puts("Emitting one ok span (filtered out) and one error span (delivered)...")

Tracer.with_span "job.sync", attributes: %{"job.type" => "sync", "service.name" => "worker"} do
  Process.sleep(10)
end

Task.start(fn ->
  Tracer.with_span "job.charge_failed",
    attributes: %{"job.type" => "charge", "service.name" => "worker"} do
    Process.sleep(15)
    Tracer.set_status(:error, "card declined")
  end
end)

receive do
  {:timeless_traces, :span, span} ->
    IO.puts("\nReceived {:timeless_traces, :span, %TimelessTraces.Span{}}")

    IO.inspect(%{
      name: span.name,
      status: span.status,
      service: span.attributes["service.name"],
      duration_ns: span.duration_ns
    })
after
  3_000 -> IO.puts("no span received")
end

Process.sleep(100)
IO.puts("\n\e[32mDone\e[0m")
