defmodule BeamNullSink do
  @behaviour TimelessBeamAcct.Sink

  @impl true
  def init(_opts), do: {:ok, %{}}
  @impl true
  def write(state, _host, _node, _tick), do: {:ok, state}
  @impl true
  def flush(state), do: {:ok, state}
  @impl true
  def close(_state), do: :ok
  @impl true
  def describe(_state), do: "discard (watch demo)"
  def check(_state), do: []
end

defmodule BeamDemo do
  # Long-lived workload groups shown in the Groups/Processes views.
  def report_loop do
    Process.register(self(), :beam_demo_report)

    Stream.repeatedly(fn ->
      Enum.reduce(1..400_000, 0, fn i, acc -> rem(acc * 31 + i, 1_000_003) end)
      Process.sleep(20)
    end)
    |> Stream.run()
  end

  def cache_loop do
    Process.register(self(), :beam_demo_cache)
    hold = for n <- 1..8_000, into: %{}, do: {n, :binary.copy(<<n::32>>, 24)}

    Stream.repeatedly(fn ->
      :maps.get(rem(:erlang.unique_integer([:positive]), 8_000) + 1, hold)
      Process.sleep(40)
    end)
    |> Stream.run()
  end

  def queue_loop do
    Process.register(self(), :beam_demo_queue)

    loop = fn loop, n ->
      Process.sleep(50)
      loop.(loop, n + 1)
    end

    loop.(loop, 0)
  end

  # Short-lived request/job traffic that fills the Jobs and Exits views.
  def traffic(n) do
    Task.Supervisor.start_child(BeamDemoSup, BeamDemo, :request, [n])
    if rem(n, 7) == 0, do: Task.Supervisor.start_child(BeamDemoSup, BeamDemo, :job, [n])
    Process.sleep(90)
    traffic(n + 1)
  end

  def request(n) do
    Enum.reduce(1..(2_000 + rem(n, 5) * 1_500), n, fn i, acc -> rem(acc * 31 + i, 1_000_003) end)

    case rem(n, 11) do
      0 -> raise "request #{n} failed"
      5 -> exit({:timeout, :upstream})
      _ -> Process.sleep(rem(n, 25) + 10)
    end
  end

  def job(n) do
    tasks =
      for part <- 1..3 do
        Task.async(fn ->
          Enum.reduce(1..(10_000 * part), n, fn i, acc -> rem(acc * 31 + i, 1_000_003) end)
          if part == 2 and rem(n, 3) == 0, do: raise("job #{n} failed"), else: :ok
        end)
      end

    try do
      Task.await_many(tasks, 5_000)
    rescue
      _ -> :error
    catch
      kind, reason -> {kind, reason}
    end
  end
end

{:ok, _} = Application.ensure_all_started(:logger)
Logger.configure(level: :emergency)
{:ok, _} = Task.Supervisor.start_link(name: BeamDemoSup)

for fun <- [:report_loop, :cache_loop, :queue_loop] do
  Task.Supervisor.start_child(BeamDemoSup, BeamDemo, fun, [])
end

spawn(fn -> BeamDemo.traffic(0) end)

collector_opts =
  case System.get_env("BEAM_WATCH_METRICS_URL") do
    nil ->
      [sink: BeamNullSink]

    metrics_url ->
      [
        sink: :http,
        metrics_url: metrics_url,
        logs_url: System.fetch_env!("BEAM_WATCH_LOGS_URL"),
        traces_url: System.fetch_env!("BEAM_WATCH_TRACES_URL")
      ]
  end

{:ok, _} =
  TimelessBeamAcct.start_link(
    Keyword.merge(
      [
        interval: 1,
        process_interval: 1,
        min_age: 0,
        records: :all,
        traces: true,
        history: 5000
      ],
      collector_opts
    )
  )

IO.puts("#{node()} ready for watch")
Process.sleep(:infinity)
