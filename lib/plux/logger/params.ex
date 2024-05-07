defmodule Plux.Logger.Params do
  @moduledoc """
  Utilities for logging request params.
  """

  @doc """
  Redacts the value of the given `params` if the key contains
  any of the terms given in `redacted_params`.

  The match is case sensitive.

  ## Examples

      iex> params = %{"access_token" => "secret", "name" => "Fernando"}
      iex> Plux.Logger.Params.redact_params(params, ["password", "token"])
      %{
        "access_token" => "[REDACTED]",
        "name" => "Fernando"
      }

  """
  @spec redact_params(map, list(atom | String.t())) :: map
  def redact_params(%{} = params, redacted_params)
      when is_list(redacted_params) do
    redact_values(params, normalize_redacted_keys(redacted_params))
  end

  defp redact_values(%module{} = struct, redacted_keys) do
    attributes =
      struct
      |> Map.from_struct()
      |> Enum.map(&redact_key_value(&1, redacted_keys))

    struct(module, attributes)
  end

  defp redact_values(%{} = map, redacted_keys) do
    Enum.into(map, %{}, &redact_key_value(&1, redacted_keys))
  end

  defp redact_values([_ | _] = list, redacted_keys) do
    if Keyword.keyword?(list) do
      Enum.map(list, &redact_key_value(&1, redacted_keys))
    else
      Enum.map(list, &redact_values(&1, redacted_keys))
    end
  end

  defp redact_values(value, _redacted_keys) do
    value
  end

  defp redact_key_value({key, value}, redacted_keys) do
    if (is_binary(key) or is_atom(key)) and String.contains?(to_string(key), redacted_keys) do
      {key, "[REDACTED]"}
    else
      {key, redact_values(value, redacted_keys)}
    end
  end

  defp normalize_redacted_keys(redacted_keys) do
    Enum.map(redacted_keys, fn
      key when is_binary(key) -> key
      key when is_atom(key) -> to_string(key)
    end)
  end
end
