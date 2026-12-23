defmodule TimelessWebsiteWeb.DemoController do
  @moduledoc """
  Tiny endpoint used by `TimelessWebsite.DemoTraffic`.

  Each request produces a real Phoenix telemetry event, an OpenTelemetry
  span (via opentelemetry_phoenix), and a structured log line, all handled
  by the embedded Timeless stack.
  """

  use TimelessWebsiteWeb, :controller

  require Logger

  def index(conn, params) do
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
          path: "/api/demo",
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

  defp random_id do
    8 |> :crypto.strong_rand_bytes() |> Base.hex_encode32(case: :lower, padding: false)
  end
end
