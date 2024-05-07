# If a file exists, then use inotify; if it does not, then always reload
defmodule Plux.CodeReloader.Server do
  @moduledoc false
  # A code reloading server that guarantees the code is reloaded serially.

  use GenServer

  @doc """
  Starts a code reloading server process linked to the current process.

  See `GenServer.start_link/3` for more information.
  """
  @spec start_link(GenServer.options()) :: GenServer.on_start()
  def start_link(options \\ []) when is_list(options) do
    GenServer.start_link(__MODULE__, :ok, options)
  end

  @doc """
  Reloads the code for the current Mix project.

  See the document of `Plux.CodeReloader` for more information.
  """
  @spec reload!(GenServer.server()) :: :noop | :ok | {:error, String.t()}
  def reload!(code_reload_server \\ __MODULE__) do
    GenServer.call(code_reload_server, :reload, :infinity)
  end

  ## Callbacks

  def init(:ok), do: {:ok, %{}}

  def handle_call(:reload, _from, state) do
    config = Mix.Project.config()
    :ok = ensure_not_stale_config!(config)

    case reload(config) do
      {:noop, _} -> {:reply, :noop, state}
      {:ok, _} -> {:reply, :ok, state}
      {:error, error} -> {:reply, {:error, inspect(error)}, state}
    end
  end

  defp ensure_not_stale_config!(config) do
    configs = Mix.Project.config_files()
    manifests = Mix.Tasks.Compile.Elixir.manifests()

    case Mix.Utils.extract_stale(configs, manifests) do
      [] ->
        :ok

      stale_configs ->
        raise """
        could not compile application: #{config[:app]}.

        You must restart your server after changing the following files:

          * #{Enum.map_join(stale_configs, "\n  * ", &Path.relative_to_cwd/1)}

        """
    end
  end

  defp reload(config) do
    consolidation_path = Mix.Project.consolidation_path(config)
    args = ["--purge-consolidation-path-if-stale", "--return-errors", consolidation_path]

    reenable_tasks(config)
    Mix.Task.run("compile", args)
  end

  defp reenable_tasks(config) do
    Mix.Task.reenable("compile")
    Mix.Task.reenable("compile.all")
    Mix.Task.reenable("compile.protocols")
    compilers = config[:compilers] || Mix.compilers()
    Enum.each(compilers, &Mix.Task.reenable("compile.#{&1}"))
  end
end
