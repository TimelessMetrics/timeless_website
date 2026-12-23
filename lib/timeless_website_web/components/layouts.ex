defmodule TimelessWebsiteWeb.Layouts do
  @moduledoc """
  Layout templates and helpers for the shared site shell.
  """

  use TimelessWebsiteWeb, :html

  # Templates live in layouts/*. The app layout is applied with
  # `plug :put_layout` in the router; the root layout wraps every page.
  embed_templates "layouts/*"

  def nav_active(conn, prefix) do
    path = Phoenix.Controller.current_path(conn)
    if prefix == "/" and path == "/", do: "is-active"
    if prefix != "/" and String.starts_with?(path, prefix), do: "is-active"
  end
end
