defmodule TimelessWebsiteWeb.SiteComponents do
  @moduledoc """
  Small shared components used across the site templates.
  """

  use Phoenix.Component

  attr :id, :string, default: "infinity-grad"
  attr :class, :string, default: nil

  def infinity(assigns) do
    ~H"""
    <svg
      class={@class}
      xmlns="http://www.w3.org/2000/svg"
      viewBox="0 0 28 16"
      fill="none"
      aria-hidden="true"
    >
      <defs>
        <linearGradient id={@id} x1="0" y1="0" x2="1" y2="1">
          <stop offset="0%" stop-color="#c4b5fd" />
          <stop offset="50%" stop-color="#6366f1" />
          <stop offset="100%" stop-color="#a78bfa" />
        </linearGradient>
      </defs>
      <path
        d="M8 2C4.5 2 2 4.7 2 8s2.5 6 6 6c2.2 0 4-1.2 5.5-3L14 10.5l.5.5c1.5 1.8 3.3 3 5.5 3 3.5 0 6-2.7 6-6s-2.5-6-6-6c-2.2 0-4 1.2-5.5 3L14 5.5 13.5 5C12 3.2 10.2 2 8 2z"
        stroke={"url(##{@id})"}
        stroke-width="1.5"
        stroke-linecap="round"
        stroke-linejoin="round"
      />
    </svg>
    """
  end
end
