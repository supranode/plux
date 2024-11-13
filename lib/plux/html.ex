defmodule Plux.HTML do
  @moduledoc """
  Set of functions to work with HTML responses.
  """

  @html_entities [
    {"&lt;", ?<},
    {"&gt;", ?>},
    {"&amp;", ?&},
    {"&quot;", ?"},
    {"&#39;", ?'}
  ]

  @doc """
  Escapes the HTML entities in the given `string`.
  """
  @spec html_escape(String.t()) :: String.t()
  def html_escape(string) when is_binary(string) do
    IO.iodata_to_binary(html_escape(string, 0, string, []))
  end

  for {html_entity, reserved_char} <- @html_entities do
    defp html_escape(<<unquote(reserved_char), rest::bits>>, offset, original, acc) do
      html_escape(rest, offset + 1, original, [acc | unquote(html_entity)])
    end
  end

  defp html_escape(<<_char, rest::bits>>, offset, original, acc) do
    html_escape(rest, offset, original, acc, 1)
  end

  defp html_escape(<<>>, _offset, _original, acc) do
    acc
  end

  for {html_entity, reserved_char} <- @html_entities do
    defp html_escape(<<unquote(reserved_char), rest::bits>>, offset, original, acc, length) do
      part = binary_part(original, offset, length)
      html_escape(rest, offset + length + 1, original, [acc, part | unquote(html_entity)])
    end
  end

  defp html_escape(<<_char, rest::bits>>, offset, original, acc, length) do
    html_escape(rest, offset, original, acc, length + 1)
  end

  defp html_escape(<<>>, 0, original, _acc, _length) do
    original
  end

  defp html_escape(<<>>, offset, original, acc, length) do
    [acc | binary_part(original, offset, length)]
  end
end
