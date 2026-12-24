dir = Path.join(System.tmp_dir!(), "timeless-website-casts/traces-http")
File.rm_rf!(dir)
File.mkdir_p!(dir)

ext = Application.app_dir(:timeless_metrics, "priv/native/timeless_sqlite_ext.so")
Application.put_env(:timeless_traces, :engine, :libsql)
Application.put_env(:timeless_traces, :extension_path, ext)
Application.put_env(:timeless_traces, :data_dir, dir)
Application.put_env(:timeless_traces, :http, port: 10429)
{:ok, _} = Application.ensure_all_started(:timeless_traces)

IO.puts("TimelessTraces HTTP listening on :10429")
Process.sleep(:infinity)
