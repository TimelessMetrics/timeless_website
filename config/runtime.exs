import Config

if System.get_env("PHX_SERVER") do
  config :timeless_website, TimelessWebsiteWeb.Endpoint, server: true
end

default_data_dir =
  if config_env() == :test, do: "priv/observability_test", else: "priv/observability"

default_demo_traffic = if config_env() == :test, do: "false", else: "true"

config :timeless_website,
  observability_data_dir: System.get_env("OBSERVABILITY_DATA_DIR", default_data_dir),
  demo_traffic: System.get_env("DEMO_TRAFFIC", default_demo_traffic) in ["true", "1", "yes"]

parse_ip = fn value ->
  value
  |> String.split(".")
  |> Enum.map(&String.to_integer/1)
  |> List.to_tuple()
end

bind_ip = System.get_env("PHX_IP")

config :timeless_website, TimelessWebsiteWeb.Endpoint,
  http:
    [port: String.to_integer(System.get_env("PORT", "4000"))] ++
      if(bind_ip, do: [ip: parse_ip.(bind_ip)], else: [])

if config_env() == :dev do
  config :timeless_website, TimelessWebsiteWeb.Endpoint,
    live_reload: [
      web_console_logger: true,
      patterns: [
        ~r"priv/static/(?!uploads/).*\.(js|css|png|jpeg|jpg|gif|svg|cast)$"E,
        ~r"priv/docs/.*\.md$"E,
        ~r"lib/timeless_website_web/router\.ex$"E,
        ~r"lib/timeless_website_web/(controllers|live|components)/.*\.(ex|heex)$"E
      ]
    ]
end

if config_env() == :prod do
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  host = System.get_env("PHX_HOST") || "timelessmetrics.com"
  port = String.to_integer(System.get_env("PORT") || "5880")
  bind_ip = System.get_env("PHX_IP") || "0.0.0.0"
  local? = host in ["localhost", "127.0.0.1"]

  config :timeless_website, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  config :timeless_website, TimelessWebsiteWeb.Endpoint,
    url: [
      host: host,
      port: if(local?, do: port, else: 443),
      scheme: if(local?, do: "http", else: "https")
    ],
    check_origin:
      [
        "https://#{host}",
        "https://www.#{host}",
        "http://#{host}:#{port}",
        "http://www.#{host}:#{port}",
        "http://localhost:#{port}",
        "http://127.0.0.1:#{port}"
      ]
      |> Enum.uniq(),
    http: [ip: parse_ip.(bind_ip), port: port],
    secret_key_base: secret_key_base
end
