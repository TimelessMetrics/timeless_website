defmodule TimelessWebsiteWeb.ErrorHTML do
  @moduledoc """
  Error pages rendered inside the site layout.
  """

  use TimelessWebsiteWeb, :html

  embed_templates "error_html/*"
end
