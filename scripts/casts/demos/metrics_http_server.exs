dir = Path.join(System.tmp_dir!(), "timeless-website-casts/metrics-http")
File.rm_rf!(dir)
File.mkdir_p!(dir)

Application.put_env(:timeless_metrics, :engine, :libsql)
{:ok, _} = Application.ensure_all_started(:timeless_metrics)
ext = Application.app_dir(:timeless_metrics, "priv/native/timeless_sqlite_ext.so")

{:ok, _} =
  Supervisor.start_link(
    [
      {TimelessMetrics, name: :metrics, data_dir: dir, engine: :libsql, extension_path: ext},
      {TimelessMetrics.HTTP, store: :metrics, port: 18429}
    ],
    strategy: :one_for_one
  )

IO.puts("TimelessMetrics HTTP listening on :18429")
Process.sleep(:infinity)
