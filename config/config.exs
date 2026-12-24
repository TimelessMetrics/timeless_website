import Config

config :timeless_website,
  generators: [timestamp_type: :utc_datetime]

# The site renders documentation from priv/docs and recordings from
# priv/static/casts. The Telemetry module and TimelessPhoenix collect real
# telemetry for the public dashboard.
config :timeless_website, TimelessWebsiteWeb.Endpoint,
  url: [host: "localhost", port: 4000, scheme: "http"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: TimelessWebsiteWeb.ErrorHTML, json: TimelessWebsiteWeb.ErrorJSON],
    root_layout: {TimelessWebsiteWeb.Layouts, :root},
    layout: {TimelessWebsiteWeb.Layouts, :app}
  ],
  pubsub_server: TimelessWebsite.PubSub,
  live_view: [signing_salt: "timeless-website"]

config :phoenix_live_view,
  root_tag_attribute: "phx-r"

config :opentelemetry, traces_exporter: {TimelessTraces.Exporter, []}

config :esbuild,
  version: "0.25.4",
  timeless_website: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

config :tailwind,
  version: "4.3.3",
  timeless_website: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

config :phoenix, :json_library, Jason

# Every Timeless store runs on the libSQL engine explicitly.
config :timeless_metrics, engine: :libsql

import_config "#{config_env()}.exs"
