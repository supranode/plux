defmodule Plux.CodeReloadError do
  @moduledoc """
  An exception raised when there is an error while reloading the code.
  """

  defexception [:diagnostics]

  @type t :: %__MODULE__{
          diagnostics: list(Mix.Task.Compiler.Diagnostic.t())
        }

  @impl Exception
  def message(%__MODULE__{diagnostics: diagnostics}) do
    {main_diagnostic, other_diagnostics} = List.pop_at(diagnostics, -1)

    """
    #{main_diagnostic.message}
    #{Enum.map_join(other_diagnostics, &format_diagnostic/1)}
    """
  end

  defp format_diagnostic(diagnostic) do
    """
    #{diagnostic.severity}: #{diagnostic.message}
    #{Exception.format_stacktrace(diagnostic.stacktrace)}
    """
  end

  @doc "Returns the stacktrace from the given `error`."
  @spec stacktrace(%__MODULE__{}) :: Exception.stacktrace()
  def stacktrace(%__MODULE__{diagnostics: diagnostics}) do
    List.last(diagnostics).stacktrace
  end
end
