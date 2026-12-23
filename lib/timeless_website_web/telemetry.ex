defmodule TimelessWebsiteWeb.Telemetry do
  @moduledoc """
  Charts shown by LiveDashboard and stored by TimelessPhoenix.

  The TimelessPhoenix reporter already stores the default VM, Phoenix,
  LiveView, and Timeless engine metrics. `metrics/0` exposes the same list
  to LiveDashboard for the built-in realtime charts.
  """

  use Supervisor

  def start_link(arg) do
    Supervisor.start_link(__MODULE__, arg, name: __MODULE__)
  end

  @impl true
  def init(_arg) do
    # telemetry_poller's built-in poller emits :vm memory, run-queue,
    # system-count, and persistent-term events automatically.
    Supervisor.init([], strategy: :one_for_one)
  end

  def metrics do
    TimelessPhoenix.DefaultMetrics.all()
  end
end
