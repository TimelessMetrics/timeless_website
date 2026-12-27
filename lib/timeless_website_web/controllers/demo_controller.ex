defmodule TimelessWebsiteWeb.DemoController do
  @moduledoc """
  Tiny endpoint used by `TimelessWebsite.DemoTraffic`.

  Each request produces a real Phoenix telemetry event, an OpenTelemetry
  span (via opentelemetry_phoenix), and a structured log line, all handled
  by the embedded Timeless stack.
  """

  use TimelessWebsiteWeb, :controller

  require Logger

  @internal_header "x-timeless-internal-demo"

  def index(conn, params) do
    if internal_request?(conn) do
      respond(conn, params)
    else
      conn |> put_status(404) |> json(%{error: "not_found"})
    end
  end

  defp respond(conn, params) do
    kind = params["kind"] || "ok"
    request_id = random_id()

    case kind do
      "created" ->
        Logger.info("demo resource created", demo_kind: kind, request_id: request_id)
        conn |> put_status(201) |> json(%{ok: true, kind: kind, id: request_id})

      "slow" ->
        Process.sleep(180)

        Logger.info("demo slow query finished",
          demo_kind: kind,
          duration_ms: 180,
          request_id: request_id
        )

        json(conn, %{ok: true, kind: kind, duration_ms: 180})

      "not_found" ->
        Logger.warning("demo resource not found",
          demo_kind: kind,
          path: "/internal/demo",
          request_id: request_id
        )

        conn |> put_status(404) |> json(%{error: "not_found"})

      "error" ->
        Logger.error("demo handler failed",
          demo_kind: kind,
          reason: "simulated failure",
          request_id: request_id
        )

        conn |> put_status(500) |> json(%{error: "simulated_failure"})

      _ ->
        Logger.info("demo request completed", demo_kind: "ok", request_id: request_id)
        json(conn, %{ok: true, kind: "ok"})
    end
  end

  defp internal_request?(conn) do
    expected = Application.get_env(:timeless_website, :internal_demo_token)
    provided = conn |> get_req_header(@internal_header) |> List.first()

    is_binary(expected) and is_binary(provided) and
      Plug.Crypto.secure_compare(provided, expected)
  end

  defp random_id do
    8 |> :crypto.strong_rand_bytes() |> Base.hex_encode32(case: :lower, padding: false)
  end
end
