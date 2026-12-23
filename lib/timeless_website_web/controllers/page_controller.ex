defmodule TimelessWebsiteWeb.PageController do
  use TimelessWebsiteWeb, :controller

  alias TimelessWebsite.Casts
  alias TimelessWebsite.Docs
  alias TimelessWebsite.Projects

  def home(conn, _params) do
    project_groups = Enum.map(Projects.categories(), &{&1, Projects.by_category(&1)})

    conn
    |> assign(:page_title, "Telemetry inside your database")
    |> assign(
      :page_description,
      "Timeless — compressed metrics, logs, and traces in SQLite/libSQL, an embedded Elixir and Phoenix observability stack, and accounting history for Linux and the BEAM."
    )
    |> render(:home,
      project_groups: project_groups,
      project_count: length(Projects.all()),
      featured_cast: Casts.get("libsql-tour"),
      docs: Docs.all()
    )
  end

  def health(conn, _params) do
    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, "ok\n")
  end
end
