defmodule DemoNullSink do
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
  def describe(_state), do: "discard (recording demo)"
  def check(_state), do: []
end

defmodule DemoWork do
  def run_task(i) do
    work = Enum.reduce(1..(5_000 * i), i, fn n, acc -> rem(acc * 31 + n, 1_000_003) end)
    if rem(i, 3) == 0, do: raise("demo task #{i} failed"), else: work
  end

  def busy do
    Enum.reduce(1..80_000_000, 0, fn i, acc -> rem(acc * 31 + i, 1_000_003) end)
  end

  def job(n) do
    tasks =
      for part <- 1..3 do
        Task.async(DemoWork, :child, [n, part])
      end

    try do
      Task.await_many(tasks, 5_000)
    rescue
      _ -> :error
    catch
      kind, reason -> {kind, reason}
    end
  end

  def child(n, part) do
    Enum.reduce(1..(30_000 * part), n, fn i, acc -> rem(acc * 31 + i, 1_000_003) end)
    if part == 2, do: raise("job #{n} failed"), else: :ok
  end
end

{:ok, _} = Application.ensure_all_started(:logger)
Logger.configure(level: :emergency)
{:ok, _} = Task.Supervisor.start_link(name: DemoTaskSupervisor)

{:ok, _} =
  TimelessBeamAcct.start_link(
    sink: DemoNullSink,
    interval: 1,
    process_interval: 1,
    min_age: 0,
    records: :all,
    traces: true,
    history: 5000
  )

Process.sleep(700)
IO.puts("\n\e[1;34m1. What this node lets the collector see\e[0m\n")
TimelessBeamAcct.check(records: :all, traces: true)
Process.sleep(2000)

Process.sleep(600)
IO.puts("\n\e[1;34m2. Run short-lived tasks and two nested job trees\e[0m\n")
IO.puts("Spawning 12 tasks (every 3rd exits abnormally) and 2 jobs with 3 child tasks each...")

Process.sleep(900)

for i <- 1..12 do
  Task.Supervisor.start_child(DemoTaskSupervisor, DemoWork, :run_task, [i])
end

for n <- 1..2 do
  Task.Supervisor.start_child(DemoTaskSupervisor, DemoWork, :job, [n])
end

Task.Supervisor.start_child(DemoTaskSupervisor, DemoWork, :busy, [])

Process.sleep(2_500)
TimelessBeamAcct.tick()
Process.sleep(400)

Process.sleep(700)
IO.puts("\n\e[1;34m3. Top processes at the last sweep\e[0m\n")
TimelessBeamAcct.top(n: 6)
Process.sleep(1500)

IO.puts("\n\e[1;34m4. Accounting records for processes that ended\e[0m\n")
TimelessBeamAcct.exits(since: "-1m", limit: 8, group: "DemoWork.run_task/1")
Process.sleep(1500)

IO.puts("\n\e[1;34m5. A job tree: each request/task as the tree of processes it was\e[0m\n")
TimelessBeamAcct.trees(since: "-1m", limit: 2, group: "DemoWork.job/1")
Process.sleep(2200)

IO.puts("\n\e[1;34m6. Collector status\e[0m\n")
status = TimelessBeamAcct.status()

IO.inspect(%{
  exits: status.exits,
  sweep: %{
    processes: status.sweep.processes,
    seconds: status.sweep.seconds,
    interval: status.sweep.interval
  },
  sink: status.writer.sink
})

Process.sleep(1500)

TimelessBeamAcct.stop()
IO.puts("\n\e[32mDone\e[0m")
