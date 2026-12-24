dir = Path.join(System.tmp_dir!(), "timeless-website-casts/metrics-alerts")
File.rm_rf!(dir)
File.mkdir_p!(dir)

Application.put_env(:timeless_metrics, :engine, :libsql)
{:ok, _} = Application.ensure_all_started(:timeless_metrics)
ext = Application.app_dir(:timeless_metrics, "priv/native/timeless_sqlite_ext.so")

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

step.("1. Create an alert rule")

show.(
  ~s|TimelessMetrics.create_alert(:metrics, name: "High CPU", metric: "cpu_usage", ...)|,
  TimelessMetrics.create_alert(:metrics,
    name: "High CPU",
    metric: "cpu_usage",
    labels: %{"host" => "web-1"},
    condition: :above,
    threshold: 50.0,
    duration: 0,
    aggregate: :avg
  )
)

step.("2. Write breaching samples and evaluate")
now = System.os_time(:second)

TimelessMetrics.write_batch(:metrics, [
  {"cpu_usage", %{"host" => "web-1"}, 91.5, now - 60},
  {"cpu_usage", %{"host" => "web-1"}, 94.2, now}
])

TimelessMetrics.evaluate_alerts(:metrics)

{:ok, [rule]} = TimelessMetrics.list_alerts(:metrics)

show.(~s|TimelessMetrics.list_alerts(:metrics)|, %{
  name: rule.name,
  metric: rule.metric,
  condition: rule.condition,
  threshold: rule.threshold,
  states: rule.states
})

step.("3. Annotate the timeline")

show.(
  ~s|TimelessMetrics.annotate(:metrics, now, "Deploy v2.3.1", tags: ["deploy"])|,
  TimelessMetrics.annotate(:metrics, now, "Deploy v2.3.1",
    description: "Rolled out new caching layer",
    tags: ["deploy", "backend"]
  )
)

show.(
  ~s|TimelessMetrics.annotations(:metrics, now - 86400, now, tags: ["deploy"])|,
  TimelessMetrics.annotations(:metrics, now - 86_400, now, tags: ["deploy"])
)

step.("4. Delete the rule")
show.(~s|TimelessMetrics.delete_alert(:metrics, 1)|, TimelessMetrics.delete_alert(:metrics, 1))

IO.puts("\n\e[32mDone\e[0m")
