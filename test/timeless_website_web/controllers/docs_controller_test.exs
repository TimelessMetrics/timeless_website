defmodule TimelessWebsiteWeb.DocsControllerTest do
  use TimelessWebsiteWeb.ConnCase

  alias TimelessWebsite.Casts
  alias TimelessWebsite.Docs

  test "docs index lists every guide", %{conn: conn} do
    conn = get(conn, ~p"/docs")
    html = html_response(conn, 200)

    assert html =~ "Everything in the Timeless family"

    for doc <- Docs.all() do
      assert html =~ ~s(href="/docs/#{doc.slug}")
    end
  end

  test "each guide renders with headings and valid cast embeds", %{conn: conn} do
    for doc <- Docs.all() do
      conn = get(conn, ~p"/docs/#{doc.slug}")
      html = html_response(conn, 200)
      assert html =~ String.replace(doc.title, "&", "&amp;")
      assert html =~ ~s(id="doc-body")

      for cast_id <- doc.casts do
        assert File.exists?(cast_path(cast_id)), "missing cast file for #{cast_id}"
        assert html =~ "/casts/#{cast_id}.cast"
      end
    end
  end

  test "every cast metadata entry has a recording file and a guide" do
    for cast <- Casts.all() do
      assert File.exists?(cast_path(cast.id)), "missing cast file: #{cast.id}.cast"
      assert Docs.get(cast.doc), "cast #{cast.id} points at unknown doc #{cast.doc}"
    end
  end

  test "cast files are asciicast v2 JSON headers", %{} do
    for cast <- Casts.all() do
      [header | _] = path = File.read!(cast_path(cast.id)) |> String.split("\n", trim: true)
      assert {:ok, %{"version" => 2, "width" => width, "height" => height}} = Jason.decode(header)
      assert is_integer(width) and width > 0
      assert is_integer(height) and height > 0
      assert length(path) > 2
    end
  end

  test "unknown guide returns the custom 404 page", %{conn: conn} do
    conn = get(conn, ~p"/docs/does-not-exist")
    html = html_response(conn, 404)
    assert html =~ "This page has no telemetry"
    assert html =~ "site-frame"
  end

  test "unknown route returns the custom 404 page with the site layout", %{conn: conn} do
    conn = get(conn, "/definitely-not-a-page")
    body = html_response(conn, 404)
    assert body =~ "This page has no telemetry"
    assert body =~ "site-frame"
  end

  test "examples page lists all casts", %{conn: conn} do
    conn = get(conn, ~p"/examples")
    html = html_response(conn, 200)

    for cast <- Casts.all() do
      assert html =~ "/casts/#{cast.id}.cast"
      assert html =~ cast.title
    end
  end

  defp cast_path(id), do: Application.app_dir(:timeless_website, "priv/static/casts/#{id}.cast")
end
