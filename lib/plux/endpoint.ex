defmodule Plux.Endpoint do
  @moduledoc """
  TODOC
  """

  defmacro __using__(options) do
    quote do
      use Plug.Builder

      require Logger

      @otp_app Keyword.fetch!(unquote(options), :otp_app)

      @doc """
      Returns the child specification to start the server
      under a supervision tree.
      """
      @spec child_spec(keyword) :: Supervisor.child_spec()
      def child_spec(options) when is_list(options) do
        env_options = Keyword.get(Application.get_env(@otp_app, __MODULE__, []), :http, [])

        child_spec =
          Plug.Cowboy.child_spec(
            scheme: :http,
            plug: __MODULE__,
            options: Keyword.merge(env_options, options)
          )

        update_in(child_spec.start, &{__MODULE__, :start_link, [&1]})
      end

      # TODOC
      @spec start_link(mfa) :: Supervisor.on_start()
      def start_link({module, function, [cowboy_ref | _] = args}) do
        case apply(module, function, args) do
          {:ok, pid} ->
            Logger.info(
              "#{inspect(__MODULE__)} started at #{cowboy_addr(cowboy_ref)}, " <>
                "(http, cowboy #{Application.spec(:cowboy)[:vsn]})"
            )

            {:ok, pid}

          {:error, error} ->
            if port_already_in_use?(error) do
              Logger.error(
                "#{inspect(__MODULE__)} failed to start at #{cowboy_addr(cowboy_ref)}, " <>
                  "port already in use"
              )
            end

            {:error, error}
        end
      end

      defp port_already_in_use?({:shutdown, {_, _, {:listen_error, _, :eaddrinuse}}}), do: true
      defp port_already_in_use?({:shutdown, {_, _, {{_, {:error, :eaddrinuse}}, _}}}), do: true
      defp port_already_in_use?(_), do: false

      defp cowboy_addr(cowboy_ref) do
        {ip, port} = :ranch.get_addr(cowboy_ref)
        "#{:inet.ntoa(ip)}:#{port}"
      end
    end
  end
end
