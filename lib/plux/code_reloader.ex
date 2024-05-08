defmodule Plux.CodeReloader do
  @moduledoc """
  A plug and module to handle automatic code reloading.

  By default the code is reloaded on every request. To avoid
  race conditions, all code reloads are funneled through a
  sequential call operation.
  """

  import Plug.Conn

  alias Plux.CodeReloadError

  @behaviour Plug

  @doc """
  Reloads code for the current Mix project.

  This function is a no-op and returns `:ok` if Mix is not available.
  """
  @spec reload :: :ok | {:error, binary()}
  def reload do
    if Code.ensure_loaded?(Mix.Project),
      do: reload!(),
      else: :ok
  end

  @doc """
  Same as `reload/1` but it will raise if Mix is not available.
  """
  @spec reload! :: :ok | {:error, String.t()}
  defdelegate reload!, to: Plux.CodeReloader.Server

  @impl Plug
  def init(_), do: :ok

  @impl Plug
  def call(conn, :ok) do
    with {:error, error} <- reload() do
      conn
      |> Plug.Debugger.render(500, :error, error, CodeReloadError.stacktrace(error), [])
      |> halt()
    else
      _ -> conn
    end
  end
end
