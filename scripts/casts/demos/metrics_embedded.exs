dir = Path.join(System.tmp_dir!(), "timeless-website-casts/metrics-embedded")
File.rm_rf!(dir)
File.mkdir_p!(dir)

ext = Application.app_dir(:timeless_metrics, "priv/native/timeless_sqlite_ext.so")
Application.put_env(:timeless_metrics, :engine, :libsql)
{:ok, _} = Application.ensure_all_started(:timeless_metrics)

{:ok, _} =
  Supervisor.start_link(
    [{TimelessMetrics, name: :metrics, data_dir: dir, engine: :libsql, extension_path: ext}],
    strategy: :one_for_one
  )

step = fn title ->
  Process.sleep(500)
  IO.puts("\n\e[1;34m#{title}\e[0m")
end

show = fn label, value ->
  IO.puts("iex> #{label}")
  IO.inspect(value)
  Process.sleep(1200)
end

now = System.os_time(:second)

step.("1. Write a batch of samples")

show.(
  ~s|TimelessMetrics.write_batch(:metrics, [{"cpu_usage", %{"host" => "web-1"}, 73.2}, ...])|,
  TimelessMetrics.write_batch(:metrics, [
    {"cpu_usage", %{"host" => "web-1"}, 73.2, now - 120},
    {"cpu_usage", %{"host" => "web-1"}, 74.1, now - 60},
    {"cpu_usage", %{"host" => "web-1"}, 71.8, now},
    {"cpu_usage", %{"host" => "web-2"}, 81.0, now - 60},
    {"cpu_usage", %{"host" => "web-2"}, 79.4, now},
    {"mem_usage", %{"host" => "web-1"}, 4_200_000, now}
  ])
)

step.("2. Query raw points for one series")

show.(
  ~s|TimelessMetrics.query(:metrics, "cpu_usage", %{"host" => "web-1"}, from: now - 3600)|,
  TimelessMetrics.query(:metrics, "cpu_usage", %{"host" => "web-1"}, from: now - 3600, to: now)
)

step.("3. Aggregate into 1-minute buckets")

show.(
  ~s|TimelessMetrics.query_aggregate(:metrics, "cpu_usage", %{"host" => "web-1"}, bucket: :minute, aggregate: :avg)|,
  TimelessMetrics.query_aggregate(:metrics, "cpu_usage", %{"host" => "web-1"},
    from: now - 3600,
    to: now,
    bucket: :minute,
    aggregate: :avg
  )
)

step.("4. Latest value and series discovery")

show.(
  ~s|TimelessMetrics.latest(:metrics, "cpu_usage", %{"host" => "web-1"})|,
  TimelessMetrics.latest(:metrics, "cpu_usage", %{"host" => "web-1"})
)

show.(~s|TimelessMetrics.list_metrics(:metrics)|, TimelessMetrics.list_metrics(:metrics))

show.(
  ~s|TimelessMetrics.label_values(:metrics, "cpu_usage", "host")|,
  TimelessMetrics.label_values(:metrics, "cpu_usage", "host")
)

IO.puts("\n\e[32mDone — data dir: #{dir}\e[0m")
