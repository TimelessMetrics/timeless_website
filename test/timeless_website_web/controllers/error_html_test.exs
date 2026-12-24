defmodule TimelessWebsiteWeb.ErrorHTMLTest do
  use TimelessWebsiteWeb.ConnCase, async: true

  # Bring render_to_string/4 for testing custom views
  import Phoenix.Template, only: [render_to_string: 4]

  test "renders 404.html" do
    assert render_to_string(TimelessWebsiteWeb.ErrorHTML, "404", "html", []) =~
             "This page has no telemetry"
  end

  test "renders 500.html" do
    assert render_to_string(TimelessWebsiteWeb.ErrorHTML, "500", "html", []) =~
             "Something went wrong"
  end
end
