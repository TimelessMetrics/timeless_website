import Config

config :timeless_website, TimelessWebsiteWeb.Endpoint,
  url: [host: "localhost", port: 4002, scheme: "http"],
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "cG1B1MUinwpJN/BFCktl9WEGGwlW9YoYediRCsnv7PHiQIsonsF+73DceMlJeu3J",
  server: false

config :timeless_website,
  demo_traffic: false,
  internal_demo_token: "test-internal-demo-token"

config :logger, level: :warning

config :phoenix, :plug_init_mode, :runtime

config :phoenix_live_view,
  enable_expensive_runtime_checks: true

config :phoenix,
  sort_verified_routes_query_params: true
