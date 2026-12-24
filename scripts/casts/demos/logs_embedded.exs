dir = Path.join(System.tmp_dir!(), "timeless-website-casts/logs-embedded")
File.rm_rf!(dir)
File.mkdir_p!(dir)

ext = Application.app_dir(:timeless_metrics, "priv/native/timeless_sqlite_ext.so")
Application.put_env(:timeless_logs, :engine, :libsql)
Application.put_env(:timeless_logs, :extension_path, ext)
Application.put_env(:timeless_logs, :data_dir, dir)
Application.put_env(:timeless_logs, :flush_interval, 60_000)
{:ok, _} = Application.ensure_all_started(:timeless_logs)
require Logger

step = fn title ->
  Process.sleep(600)
  IO.puts("\n\e[1;34m#{title}\e[0m")
end

show = fn label, value ->
  IO.puts("iex> #{label}")
  IO.inspect(value)
  Process.sleep(1400)
end

step.("1. Logger output is captured by the TimelessLogs handler")
Logger.info("user signed in", service: "web", user_id: "u_1042")
Process.sleep(350)
Logger.debug("cache lookup", service: "web", cache: "session", key: "sess:abc")
Process.sleep(350)
Logger.warning("slow query detected", service: "api", duration_ms: 850, table: "orders")
Process.sleep(350)
Logger.error("payment declined", service: "payments", status: "402", reason: "card_expired")
Process.sleep(350)
Logger.error("upstream timeout", service: "api", status: "504", timeout_ms: 5000)
Process.sleep(350)
Process.sleep(150)
IO.puts("Logged 5 entries with structured metadata.")
Process.sleep(900)

step.("2. Flush and query")
show.("TimelessLogs.flush()", TimelessLogs.flush())

show.(
  ~s|TimelessLogs.query(level: :error, limit: 10)|,
  TimelessLogs.query(level: :error, limit: 10)
)

show.(
  ~s|TimelessLogs.query(metadata: %{service: "payments"}, limit: 5)|,
  TimelessLogs.query(metadata: %{service: "payments"}, limit: 5)
)

step.("3. Stream and field discovery")
count = TimelessLogs.stream(since: DateTime.add(DateTime.utc_now(), -60)) |> Enum.count()
IO.puts("TimelessLogs.stream(...) |> Enum.count() => #{count}")

show.(~s|TimelessLogs.field_values("service")|, TimelessLogs.field_values("service"))

step.("4. Live subscription")
{:ok, _} = TimelessLogs.subscribe(level: :error)

Task.start(fn ->
  Logger.error("live tail: connection refused", service: "gateway", target: "redis")
end)

receive do
  {:timeless_logs, :entry, entry} ->
    IO.puts("received subscription message:")
    IO.inspect(entry)
after
  2_000 -> IO.puts("no entry received")
end

step.("5. Storage statistics")
{:ok, stats} = TimelessLogs.stats()

IO.inspect(%{
  engine: stats.storage_mode,
  entries: stats.total_entries,
  blocks: stats.total_blocks,
  bytes: stats.disk_size
})

IO.puts("\n\e[32mDone\e[0m")
