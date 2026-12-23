defmodule TimelessWebsiteWeb.ErrorHTML do
  @moduledoc """
  Fallback HTML error renderer.
  """

  use TimelessWebsiteWeb, :html

  def render(template, _assigns) do
    Phoenix.Controller.status_message_from_template(template)
  end
end
