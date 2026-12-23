import Config

config :timeless_website, TimelessWebsiteWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4000],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "18rnLhwDyyrU9LppTf5wu6KnyAQ5Iw4Q7u4kQvYCloUej0gC3A4jVyUuA/p8T0bA",
  watchers: [
    esbuild: {Esbuild, :install_and_run, [:timeless_website, ~w(--sourcemap=inline --watch)]},
    tailwind: {Tailwind, :install_and_run, [:timeless_website, ~w(--watch)]}
  ]

config :timeless_website, dev_routes: true

config :logger, :default_formatter, format: "[$level] $message\n"
config :phoenix, :stacktrace_depth, 20
config :phoenix, :plug_init_mode, :runtime

config :phoenix_live_view,
  debug_heex_annotations: true,
  debug_attributes: true,
  enable_expensive_runtime_checks: true
