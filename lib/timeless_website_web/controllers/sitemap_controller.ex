defmodule TimelessWebsiteWeb.SitemapController do
  use TimelessWebsiteWeb, :controller

  alias TimelessWebsite.Docs

  def index(conn, _params) do
    base = String.trim_trailing(TimelessWebsiteWeb.Endpoint.url(), "/")

    paths =
      ["/", "/docs", "/examples"] ++
        Enum.map(Docs.all(), &"/docs/#{&1.slug}")

    urls =
      paths
      |> Enum.map(&String.trim_trailing(&1, "/"))
      |> Enum.map(fn
        "" -> base <> "/"
        path -> base <> path
      end)

    body =
      [
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n",
        "<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n",
        Enum.map(urls, fn url ->
          "  <url><loc>#{xml_escape(url)}</loc></url>\n"
        end),
        "</urlset>\n"
      ]
      |> IO.iodata_to_binary()

    conn
    |> put_resp_content_type("application/xml")
    |> send_resp(200, body)
  end

  defp xml_escape(value) do
    value
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
  end
end
