defmodule TimelessWebsite.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    observability_data_dir =
      Application.get_env(:timeless_website, :observability_data_dir, "priv/observability")

    traffic =
      if Application.get_env(:timeless_website, :demo_traffic, true),
        do: [TimelessWebsite.DemoTraffic],
        else: []

    children =
      [
        TimelessWebsiteWeb.Telemetry,
        {TimelessPhoenix,
         data_dir: observability_data_dir,
         timeless: [
           raw_retention_seconds: 14 * 86_400,
           daily_retention_seconds: 365 * 86_400
         ],
         timeless_logs: [retention_max_age: 7 * 86_400],
         timeless_traces: [retention_max_age: 7 * 86_400]},
        {DNSCluster,
         query: Application.get_env(:timeless_website, :dns_cluster_query) || :ignore},
        {Phoenix.PubSub, name: TimelessWebsite.PubSub},
        {Task.Supervisor, name: TimelessWebsite.TaskSupervisor}
      ] ++
        traffic ++
        [TimelessWebsiteWeb.Endpoint]

    opts = [strategy: :one_for_one, name: TimelessWebsite.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed) do
    TimelessWebsiteWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
