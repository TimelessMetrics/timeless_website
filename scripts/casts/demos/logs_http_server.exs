dir = Path.join(System.tmp_dir!(), "timeless-website-casts/logs-http")
File.rm_rf!(dir)
File.mkdir_p!(dir)

ext = Application.app_dir(:timeless_metrics, "priv/native/timeless_sqlite_ext.so")
Application.put_env(:timeless_logs, :engine, :libsql)
Application.put_env(:timeless_logs, :extension_path, ext)
Application.put_env(:timeless_logs, :data_dir, dir)
{:ok, _} = Application.ensure_all_started(:timeless_logs)
{:ok, _} = Supervisor.start_link([{TimelessLogs.HTTP, port: 19428}], strategy: :one_for_one)

IO.puts("TimelessLogs HTTP listening on :19428")
Process.sleep(:infinity)
