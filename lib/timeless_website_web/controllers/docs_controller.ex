defmodule TimelessWebsiteWeb.DocsController do
  use TimelessWebsiteWeb, :controller

  alias TimelessWebsite.Docs

  def index(conn, _params) do
    docs = Docs.all()

    conn
    |> assign(:page_title, "Documentation")
    |> assign(
      :page_description,
      "Guides for timeless-libsql, TimelessMetrics, TimelessLogs, TimelessTraces, the Phoenix suite, and accounting tools."
    )
    |> render(:index, groups: Docs.grouped(), docs_count: length(docs))
  end

  def show(conn, %{"slug" => slug}) do
    case Docs.get(slug) do
      nil ->
        conn
        |> put_status(:not_found)
        |> put_view(html: TimelessWebsiteWeb.ErrorHTML)
        |> render(:"404")

      doc ->
        {prev, next} = Docs.neighbours(slug)

        conn
        |> assign(:page_title, doc.title)
        |> assign(:page_description, doc.description)
        |> render(:show,
          doc: doc,
          prev: prev,
          next: next,
          groups: Docs.grouped()
        )
    end
  end
end
