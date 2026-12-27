defmodule TimelessWebsite.DemoTraffic do
  @moduledoc """
  Generates a small, steady stream of real HTTP activity so the public
  dashboard has live metrics, logs, and traces even when nobody is browsing.

  Every request exercises the full Phoenix pipeline: endpoint span, router,
  controller, Logger metadata with trace/span ids, and Ecto/Phoenix telemetry.

  Set `DEMO_TRAFFIC=false` to disable it.
  """

  use GenServer

  @interval 2_000
  @kinds [
    {"ok", 5},
    {"created", 2},
    {"slow", 1},
    {"not_found", 1},
    {"error", 1}
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Process.send_after(self(), :tick, 800)
    {:ok, %{tick: 0}}
  end

  @impl true
  def handle_info(:tick, %{tick: tick} = state) do
    kind = pick_kind()
    token = Application.fetch_env!(:timeless_website, :internal_demo_token)

    Task.Supervisor.start_child(TimelessWebsite.TaskSupervisor, fn ->
      Req.get(demo_url(kind),
        headers: [{"x-timeless-internal-demo", token}],
        retry: false,
        receive_timeout: 3_000
      )
    end)

    Process.send_after(self(), :tick, @interval)
    {:noreply, %{state | tick: tick + 1}}
  end

  defp pick_kind do
    total = Enum.sum(Enum.map(@kinds, &elem(&1, 1)))
    roll = :rand.uniform(total)

    Enum.reduce_while(@kinds, roll, fn {kind, weight}, acc ->
      if acc <= weight, do: {:halt, kind}, else: {:cont, acc - weight}
    end)
  end

  defp demo_url(kind) do
    port = endpoint_port()
    "http://127.0.0.1:#{port}/internal/demo?kind=#{kind}"
  end

  defp endpoint_port do
    Application.get_env(:timeless_website, TimelessWebsiteWeb.Endpoint, [])
    |> Keyword.get(:http, [])
    |> Keyword.get(:port)
    |> case do
      port when is_integer(port) -> port
      _ -> String.to_integer(System.get_env("PORT", "4000"))
    end
  end
end
