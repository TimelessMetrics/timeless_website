defmodule TimelessWebsiteWeb.ExamplesController do
  use TimelessWebsiteWeb, :controller

  alias TimelessWebsite.Casts

  def index(conn, _params) do
    conn
    |> assign(:page_title, "Asciinema examples")
    |> assign(
      :page_description,
      "Terminal recordings for every feature in the Timeless family: SQLite tables, metrics, logs, traces, Phoenix dashboards, and accounting."
    )
    |> render(:index, casts: Casts.all(), categories: Casts.categories())
  end
end
