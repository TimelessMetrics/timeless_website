dir = Path.join(System.tmp_dir!(), "timeless-website-casts/traces-http")
File.rm_rf!(dir)
File.mkdir_p!(dir)

Application.put_env(:timeless_traces, :storage, :memory)
Application.put_env(:timeless_traces, :data_dir, dir)
Application.put_env(:timeless_traces, :flush_interval, 60_000)
{:ok, _} = Application.ensure_all_started(:timeless_traces)

{:ok, _} =
  Supervisor.start_link(
    [{TimelessTraces.HTTP, port: 10429}],
    strategy: :one_for_one
  )

IO.puts("TimelessTraces HTTP listening on :10429")
Process.sleep(:infinity)
