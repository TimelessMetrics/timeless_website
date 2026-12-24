dir = Path.join(System.tmp_dir!(), "timeless-website-casts/metrics-forecasting")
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
  Process.sleep(600)
  IO.puts("\n\e[1;34m#{title}\e[0m")
end

step.("1. Seed 36 hours of 5-minute samples with a daily cycle")
now = System.os_time(:second)
start = now - 36 * 3600

points =
  for i <- 0..(36 * 12 - 1) do
    ts = start + i * 300
    hour = rem(div(ts, 3600), 24)
    base = 55.0 + 18.0 * :math.sin(2 * :math.pi() * hour / 24)
    spike = if i in [300, 301, 302], do: 45.0, else: 0.0
    {"cpu_usage", %{"host" => "web-1"}, Float.round(base + spike, 2), ts}
  end

:ok = TimelessMetrics.write_batch(:metrics, points)
IO.puts("Wrote #{length(points)} samples over 36 hours.")
Process.sleep(1400)

step.("2. Forecast the next 6 hours")

{:ok, results} =
  TimelessMetrics.forecast(:metrics, "cpu_usage", %{"host" => "web-1"},
    from: now - 86_400,
    horizon: 21_600,
    bucket: {300, :seconds},
    aggregate: :avg
  )

[r | _] = results
IO.puts("Historical points: #{length(r.data)} | forecast points: #{length(r.forecast)}")
IO.inspect(Enum.take(r.forecast, 4), label: "first forecast points")
Process.sleep(1600)

step.("3. Detect anomalies (sensitivity: :high)")

{:ok, [analysis | _]} =
  TimelessMetrics.detect_anomalies(:metrics, "cpu_usage", %{"host" => "web-1"},
    from: now - 86_400,
    to: now,
    bucket: {300, :seconds},
    sensitivity: :high
  )

flagged = Enum.filter(analysis.analysis, & &1.anomaly)
IO.puts("Analyzed #{length(analysis.analysis)} buckets, #{length(flagged)} flagged as anomalies")
IO.inspect(Enum.take(flagged, 3))
Process.sleep(1600)

step.("4. Low-level forecast API")

{:ok, predictions} =
  TimelessMetrics.Forecast.predict(
    Enum.map(r.data, fn {ts, v} -> {ts, v} end),
    horizon: 3600,
    bucket: 300
  )

IO.puts("Direct Forecast.predict/2 returned #{length(predictions)} predicted points")
IO.inspect(Enum.take(predictions, 3))
Process.sleep(1400)

IO.puts("\n\e[32mDone\e[0m")
