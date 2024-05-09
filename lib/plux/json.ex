defmodule Plux.JSON do
  @moduledoc """
  Set of functions to work with JSON responses.
  """

  import Plug.Conn

  @doc """
  Sends a JSON response with the given `body`.

  ## Examples

      iex> json(conn, %{id: 1})

  """
  @spec json(Plug.Conn.t(), term) :: Plug.Conn.t()
  def json(%Plug.Conn{} = conn, body), do: json(conn, conn.status || 200, body)

  @doc """
  Sends a JSON response with a given `status` and `body`.

  ## Examples

      iex> json(conn, :ok, %{id: 1})
      iex> json(conn, 404, %{error: :not_found})

  """
  @spec json(Plug.Conn.t(), Plug.Conn.status(), term) :: Plug.Conn.t()
  def json(%Plug.Conn{} = conn, status, data) do
    conn
    |> put_resp_header("content-type", "application/json; charset=utf-8")
    |> send_resp(status, Jason.encode_to_iodata!(data))
  end
end
