dir = Path.join(System.tmp_dir!(), "timeless-website-casts/traces-embedded")
File.rm_rf!(dir)
File.mkdir_p!(dir)

ext = Application.app_dir(:timeless_metrics, "priv/native/timeless_sqlite_ext.so")
Application.put_env(:timeless_traces, :engine, :libsql)
Application.put_env(:timeless_traces, :extension_path, ext)
Application.put_env(:timeless_traces, :data_dir, dir)
Application.put_env(:opentelemetry, :span_processor, :simple)
Application.put_env(:opentelemetry, :traces_exporter, {TimelessTraces.Exporter, []})

Application.put_env(:opentelemetry, :resource, %{
  "service.name" => "checkout-service",
  "host.name" => "demo-host"
})

{:ok, _} = Application.ensure_all_started(:timeless_traces)

require OpenTelemetry.Tracer, as: Tracer

step = fn title -> IO.puts("\n\e[1;34m#{title}\e[0m") end

show = fn label, value ->
  IO.puts("iex> #{label}")
  IO.inspect(value)
end

show_result = fn label, {:ok, result} ->
  IO.puts("iex> #{label}")

  IO.inspect(%{
    total: result.total,
    entries:
      Enum.map(result.entries, fn span ->
        %{
          name: span.name,
          kind: span.kind,
          status: span.status,
          duration_ns: span.duration_ns,
          trace_id: span.trace_id
        }
      end)
  })
end

step.("1. Emit OpenTelemetry spans through the SDK")

service = %{"service.name" => "checkout-service", "host.name" => "demo-host"}

Tracer.with_span "GET /checkout",
  attributes:
    Map.merge(service, %{
      "http.method" => "GET",
      "http.route" => "/checkout",
      "http.status_code" => 200
    }) do
  Process.sleep(30)

  Tracer.with_span "SELECT orders",
    attributes: Map.merge(service, %{"db.system" => "postgresql", "db.sql.table" => "orders"}) do
    Process.sleep(12)
  end

  Tracer.with_span "POST payments/charge",
    attributes: Map.merge(service, %{"http.method" => "POST", "rpc.system" => "grpc"}) do
    Process.sleep(50)
    Tracer.set_status(:error, "upstream timeout")
  end
end

IO.puts("Spans exported via TimelessTraces.Exporter")
TimelessTraces.flush()

step.("2. Query spans by service and status")

show_result.(
  ~s|TimelessTraces.query(service: "checkout-service", status: :error)|,
  TimelessTraces.query(service: "checkout-service", status: :error)
)

step.("3. Service and operation discovery")
show.(~s|TimelessTraces.services()|, TimelessTraces.services())

show.(
  ~s|TimelessTraces.operations("checkout-service")|,
  TimelessTraces.operations("checkout-service")
)

step.("4. Reassemble one trace")
{:ok, result} = TimelessTraces.query(service: "checkout-service", limit: 10)
trace_id = result.entries |> List.first() |> Map.get(:trace_id)

{:ok, spans} = TimelessTraces.trace(trace_id)
IO.puts(~s|iex> TimelessTraces.trace("#{trace_id}")|)

IO.inspect(
  Enum.map(spans, fn s ->
    %{name: s.name, status: s.status, duration_ms: Float.round(s.duration_ns / 1_000_000, 2)}
  end)
)

step.("5. Slow-span filter")

show_result.(
  ~s|TimelessTraces.query(min_duration: 20_000_000)|,
  TimelessTraces.query(min_duration: 20_000_000)
)

step.("6. Storage statistics")
{:ok, stats} = TimelessTraces.stats()

IO.inspect(%{
  entries: stats.total_entries,
  blocks: stats.total_blocks,
  bytes: stats.disk_size
})

IO.puts("\n\e[32mDone\e[0m")
