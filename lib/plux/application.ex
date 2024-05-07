defmodule Plux.Application do
  @moduledoc false
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications

  use Application

  @impl Application
  def start(_type, _args) do
    children = [
      {Plux.CodeReloader.Server, name: Plux.CodeReloader.Server}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    Supervisor.start_link(children, strategy: :one_for_one, name: Plux.Supervisor)
  end
end
