defmodule Plux.Parsers.OctetStream do
  @moduledoc """
  Parses `application/octet-stream` request body.

  The parser will return a binary or a `File.Stream` depending on the
  body size (configured via `:file_threshold_length`).

  ## Options

  All options supported by `Plug.Conn.read_body/2` are also supported here.
  They are repeated here for convenience:

    * `:file_threshold_length` - sets the maximum number of bytes after which
      the content is no longer returned as a binary. Defaults to 8_000_000 bytes

    * `:length` - sets the maximum number of bytes to read from the request,
      defaults to 1_000_000_000 bytes

    * `:read_length` - sets the amount of bytes to read at one time from the
      underlying socket to fill the chunk, defaults to 1_000_000 bytes

    * `:read_timeout` - sets the timeout for each socket read, defaults to
      15_000ms

    * `:body_param` - the name of the parameter in `Plug.Conn.body_params` in which
      the result will be assigned. Defaults to `:body`

  """

  @behaviour Plug.Parsers

  @impl Plug.Parsers
  def init(options) when is_list(options) do
    length = Keyword.get(options, :length, 1_000_000_000)
    file_threshold_length = Keyword.get(options, :file_threshold_length, 8_000_000)
    read_length = Keyword.get(options, :read_length, 1_000_000)
    read_timeout = Keyword.get(options, :read_timeout, 15_000)
    body_param = Keyword.get(options, :body_param, "body")

    if not is_integer(length) or length <= 0 do
      raise ArgumentError, ":length option for #{inspect(__MODULE__)} must be a positive integer"
    end

    if not is_integer(file_threshold_length) or file_threshold_length <= 0 do
      raise ArgumentError,
            ":file_threshold_length option for #{inspect(__MODULE__)} must be a positive integer"
    end

    if not is_integer(read_length) or read_length <= 0 do
      raise ArgumentError,
            ":read_length option for #{inspect(__MODULE__)} must be a positive integer"
    end

    if not is_integer(read_timeout) or read_timeout <= 0 do
      raise ArgumentError,
            ":read_timeout option for #{inspect(__MODULE__)} must be a positive integer"
    end

    if not is_binary(body_param) and not is_atom(body_param) do
      raise ArgumentError,
            ":body_param option for #{inspect(__MODULE__)} must be an atom or a string"
    end

    if length < read_length do
      raise ArgumentError,
            ":length option for #{inspect(__MODULE__)} must be greater or equal to :read_length"
    end

    %{
      length: length,
      file_threshold_length: file_threshold_length,
      body_param: body_param,
      read_body_options: [
        length: read_length,
        read_length: read_length,
        read_timeout: read_timeout
      ]
    }
  end

  @impl Plug.Parsers
  def parse(conn, "application", "octet-stream", _headers, config) do
    case parse_content_length_header(conn) do
      {:ok, content_length} when content_length > config.length ->
        {:error, :too_large, conn}

      _ ->
        with {:ok, data, conn} <- body_to_binary_or_file_stream(conn, "", 0, config) do
          {:ok, %{to_string(config.body_param) => data}, conn}
        end
    end
  end

  def parse(conn, _type, _subtype, _headers, _config) do
    {:next, conn}
  end

  defp body_to_binary_or_file_stream(conn, acc, current_length, config) do
    case Plug.Conn.read_body(conn, config.read_body_options) do
      {:ok, data, conn} ->
        current_length = current_length + byte_size(data)

        cond do
          current_length > config.length ->
            {:error, :too_large, conn}

          current_length > config.file_threshold_length ->
            {path, file} = open_tmp_file!()
            :ok = IO.binwrite(file, IO.iodata_to_binary([acc | data]))
            :ok = File.close(file)
            {:ok, File.stream!(path), conn}

          true ->
            {:ok, IO.iodata_to_binary([acc | data]), conn}
        end

      {:more, data, conn} ->
        current_length = current_length + byte_size(data)

        cond do
          current_length > config.length ->
            {:error, :too_large, conn}

          current_length > config.file_threshold_length ->
            {path, file} = open_tmp_file!()
            :ok = IO.binwrite(file, IO.iodata_to_binary([acc | data]))

            try do
              with :ok <- body_to_file(conn, file, current_length, config) do
                {:ok, File.stream!(path), conn}
              end
            after
              :ok = File.close(file)
            end

          true ->
            body_to_binary_or_file_stream(conn, [acc | data], current_length, config)
        end

      {:error, :timeout} ->
        raise Plug.TimeoutError

      {:error, _} ->
        raise Plug.BadRequestError
    end
  end

  defp body_to_file(conn, file, current_length, config) do
    case Plug.Conn.read_body(conn, config.read_body_options) do
      {:ok, data, conn} ->
        if current_length + byte_size(data) > config.length,
          do: {:error, :too_large, conn},
          else: IO.binwrite(file, data)

      {:more, data, conn} ->
        current_length = current_length + byte_size(data)

        if current_length > config.length do
          {:error, :too_large, conn}
        else
          :ok = IO.binwrite(file, data)
          body_to_file(conn, file, current_length, config)
        end

      {:error, :timeout} ->
        raise Plug.TimeoutError

      {:error, _} ->
        raise Plug.BadRequestError
    end
  end

  defp open_tmp_file! do
    # Plug.Upload.random_file!/1 returns a temporary file to store the content,
    # but it also monitors the current process to delete the file after the
    # process that requested the file dies.
    #
    # See `Plug.Upload` for more information.
    path = Plug.Upload.random_file!("octet_stream")
    file = File.open!(path, [:write, :binary, :delayed_write, :raw])
    {path, file}
  end

  defp parse_content_length_header(conn) do
    with [content_length_string] <- Plug.Conn.get_req_header(conn, "content-length"),
         {content_length, ""} <- Integer.parse(content_length_string) do
      {:ok, content_length}
    else
      _ -> :error
    end
  end
end
