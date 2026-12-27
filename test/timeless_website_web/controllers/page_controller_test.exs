defmodule TimelessWebsiteWeb.PageControllerTest do
  use TimelessWebsiteWeb.ConnCase

  test "GET / renders the landing page", %{conn: conn} do
    conn = get(conn, ~p"/")

    html = html_response(conn, 200)
    assert html =~ "Telemetry that lives"
    assert html =~ "timeless-sqlite"
    assert html =~ "timeless_phoenix"
    assert html =~ "timeless-acct"
    assert html =~ "timeless_beam_acct"
    assert html =~ "~14.8×"
    assert html =~ "~18.9×"
    assert html =~ "/dashboard"
    assert html =~ "/casts/libsql-tour.cast"
    assert html =~ ~s(property="og:title")
    assert html =~ ~s(property="og:image")
    assert html =~ "/images/og-image.png"
    assert html =~ ~s(name="twitter:card")
    assert html =~ ~s(rel="canonical")
  end

  test "GET /sitemap.xml lists the site pages and every guide", %{conn: conn} do
    conn = get(conn, "/sitemap.xml")
    assert response(conn, 200) =~ "<urlset"
    assert get_resp_header(conn, "content-type") |> hd() =~ "application/xml"
    body = response(conn, 200)

    for doc <- TimelessWebsite.Docs.all() do
      assert body =~ "/docs/#{doc.slug}"
    end

    assert body =~ "http://localhost:4002/"
    assert body =~ "/examples"
  end

  test "OG image asset exists" do
    path = Application.app_dir(:timeless_website, "priv/static/images/og-image.png")
    assert File.exists?(path)
    assert File.read!(path) |> binary_part(0, 8) == <<137, 80, 78, 71, 13, 10, 26, 10>>
  end

  test "GET / serves the favicon assets", %{conn: conn} do
    conn = get(conn, "/favicon.svg")
    assert response(conn, 200) =~ "<svg"

    conn = get(conn, "/favicon.ico")
    body = response(conn, 200)
    assert binary_part(body, 0, 4) == <<0, 0, 1, 0>>
  end

  test "GET /health returns ok", %{conn: conn} do
    conn = get(conn, ~p"/health")
    assert response(conn, 200) == "ok\n"
  end

  test "GET /internal/demo is token-only and returns kind-specific status", %{conn: conn} do
    assert get(conn, ~p"/api/demo").status == 404
    assert json_response(get(build_conn(), ~p"/internal/demo"), 404)["error"] == "not_found"

    conn = put_req_header(build_conn(), "x-timeless-internal-demo", "wrong-token")
    assert json_response(get(conn, ~p"/internal/demo"), 404)["error"] == "not_found"

    conn = build_conn() |> put_req_header("x-timeless-internal-demo", "test-internal-demo-token")

    assert json_response(get(conn, ~p"/internal/demo", %{"kind" => "created"}), 201)["kind"] ==
             "created"

    conn = build_conn() |> put_req_header("x-timeless-internal-demo", "test-internal-demo-token")

    assert json_response(get(conn, ~p"/internal/demo", %{"kind" => "not_found"}), 404)["error"] ==
             "not_found"
  end

  test "GET /dashboard redirects to the LiveDashboard home", %{conn: conn} do
    conn = get(conn, "/dashboard")
    assert redirected_to(conn) == "/dashboard/home"
  end

  test "dashboard pages are mounted" do
    routes = Phoenix.Router.routes(TimelessWebsiteWeb.Router)
    paths = Enum.map(routes, & &1.path)

    assert "/dashboard" in paths
    assert "/dashboard/:page" in paths
    assert "/timeless/downloads" in paths
  end
end
