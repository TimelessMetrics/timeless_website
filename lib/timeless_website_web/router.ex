defmodule TimelessWebsiteWeb.Router do
  use TimelessWebsiteWeb, :router

  import TimelessPhoenix.Router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {TimelessWebsiteWeb.Layouts, :root}
    plug :put_layout, html: {TimelessWebsiteWeb.Layouts, :app}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/" do
    get "/sitemap.xml", TimelessWebsiteWeb.SitemapController, :index
  end

  scope "/", TimelessWebsiteWeb do
    pipe_through :browser

    get "/", PageController, :home
    get "/health", PageController, :health
    get "/docs", DocsController, :index
    get "/docs/:slug", DocsController, :show
    get "/examples", ExamplesController, :index
  end

  scope "/" do
    pipe_through :browser

    # Public LiveDashboard: built-in charts with Timeless history plus the
    # Timeless metrics, logs, and traces pages.
    timeless_phoenix_dashboard("/dashboard",
      metrics: TimelessWebsiteWeb.Telemetry,
      live_dashboard: [allow_destructive_actions: false]
    )
  end

  scope "/api", TimelessWebsiteWeb do
    pipe_through :api

    get "/demo", DemoController, :index
  end
end
