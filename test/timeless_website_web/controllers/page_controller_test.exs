defmodule TimelessWebsiteWeb.PageControllerTest do
  use TimelessWebsiteWeb.ConnCase

  test "GET / renders the landing page", %{conn: conn} do
    conn = get(conn, ~p"/")

    html = html_response(conn, 200)
    assert html =~ "Telemetry that lives"
    assert html =~ "timeless-libsql"
    assert html =~ "timeless_phoenix"
    assert html =~ "timeless-acct"
    assert html =~ "timeless_beam_acct"
    assert html =~ "/dashboard"
    assert html =~ "/casts/libsql-tour.cast"
  end

  test "GET /health returns ok", %{conn: conn} do
    conn = get(conn, ~p"/health")
    assert response(conn, 200) == "ok\n"
  end

  test "GET /api/demo returns kind-specific status", %{conn: conn} do
    conn = get(conn, ~p"/api/demo", %{"kind" => "created"})
    assert json_response(conn, 201)["kind"] == "created"

    conn = get(build_conn(), ~p"/api/demo", %{"kind" => "not_found"})
    assert json_response(conn, 404)["error"] == "not_found"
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
