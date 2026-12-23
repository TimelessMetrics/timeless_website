defmodule TimelessWebsiteWeb.ConnCase do
  @moduledoc """
  Test case for controller and route tests.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      @endpoint TimelessWebsiteWeb.Endpoint

      use TimelessWebsiteWeb, :verified_routes

      import Plug.Conn
      import Phoenix.ConnTest
      import TimelessWebsiteWeb.ConnCase
    end
  end

  setup _tags do
    {:ok, conn: Phoenix.ConnTest.build_conn()}
  end
end
