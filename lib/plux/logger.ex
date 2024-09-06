defmodule Plux.Logger do
  @moduledoc """
  A logger for `Plug` requests.

  To use it, attach the `Plux.Logger` to the events published
  by the `Plug.Telemetry` plug:

      # lib/my_app/application.ex
      def start(_type, _args) do
        Plux.Logger.attach([:my, :plug])

        # ...
      end

  The logger will then listen to the `Plug.Telemetry` and
  `Plug.Router` events to log the information of each request.

  To avoid duplicate log messages, `Plug.Logger` must be _unplugged_.

  ## Metadata

  The log of each request is enriched with the following metadata:

    * `:request_method` - the method of the request as a binary string,
      for example `"GET"`.

    * `:request_scheme` - the request scheme as an atom, for
      example `:http`.

    * `:request_host` - the requested host as a binary string, for
      example `"www.example.com"`.

    * `:request_port` - the requested port as an integer, for
      example `80`.

    * `:request_path` - the requested path as a binary string, for
      example `/check`.

    * `:request_header_accept` - the content of the `Accept` header.

    * `:request_header_referer` - the content of the `Referer` header.

    * `:request_header_user_agent` - the content of the `User-Agent` header.

    * `:request_header_x_forwarded_for` - the content of the
      `X-Forwarded-For` header.

    * `:request_ip` - the network peer IP address of the request as
      a binary string, for example "127.0.0.1".

    * `:response_status_code` - the status code sent in the response as an
      integer, for example `200`.

    * `:response_time_seconds` - the response time in seconds as a float,
      for example `0.008124`.

  ## Parameter redaction

  When logging, sensitive parameters such as passwords and tokens
  must be redacted. Parameters to be redacted can be expressed via
  the `:redacted_params` option:

      config :plux, Plux.Logger,
        redacted_params: ["password", "token", "secret", "code"]

  With the configuration above, any parameter that contains the
  terms `password`, `token`, or `secret` will be redacted.
  The match is case sensitive.

  The default value of `:redacted_params` is `[:password, :token, :secret]`.

  ## Options

  The accepted options are:

    * `:log_level` - the log level at which this plug should log
      the request information. Defaults to `:info`. See
      `t:Logger.level/0` for the list of available log levels.
      If set to `:none`, disables any logging.

    * `:multiline` - if `true` (the default), the request information
      will be logged in multiple log messages:

          15:54:30.023 [info]  GET /index.html
          15:54:30.023 [info]  Parameters: %{"name" => "Fernando"}
          15:54:30.795 [info]  Sent 200 in 572ms

      If `false`, the request information will be logged in
      one single log message (before sending the response):

          15:54:30.795 [info]  GET /index.html - Sent 200 in 572ms - Parameters: %{"name" => "Fernando"}

      This format is recommended for production-like environments.

    * `:request_headers` - a keyword list that defines the mapping
      between `Logger` metadata keys and the request headers
      normalized to lowercase. Defaults to `[]`.

    * `:response_headers` - a keyword list that defines the mapping
      between `Logger` metadata keys and the response headers
      normalized to lowercase. Defaults to `[]`.

    * `:redacted_params` - a list of terms that indicate which
      parameters must be redacted. The match is case sensitive.
      Defaults to `[:password, :token, :secret]`. See "Parameter
      redaction" for more information.

    * `:dispatch_event` - the name of the event emitted before
      dispatching a matched route. The event is used to log the
      parameters of the request when `:multiline` is set to `true`
      (when `:multiline` is set to `false` parameters are always
      logged). If no event is emitted, `nil` is accepted. The event
      metadata must include the `Plug.Conn` stored under the `:conn`
      key. Defaults to `[:plug, :router_dispatch, :start]`.

  These options can also be configured globally:

      config :plux, Plux.Logger,
        multiline: true,
        log_level: :debug,
        request_headers: [request_header_cf_request_id: "cf-request-id"],
        redacted_params: ["password", "token", "secret", "code"],
        dispatch_event: [:phoenix, :router_dispatch, :start]

  ## Phoenix

  To avoid duplicate log messages, the Phoenix logger must be disabled:

      # config/config.exs
      config :phoenix, :logger, false

  """

  require Logger

  import Plux.Logger.Params, only: [redact_params: 2]

  @log_levels [:emergency, :alert, :critical, :error, :warning, :notice, :info, :debug]

  @doc """
  Attaches the logger to the given `plug_telemetry_event_prefix`.

  Raises an `ArgumentError` error if the telemetry events (or the
  dispatch event) are already attached with a different configuration.

  See the "Options" section in the module document for the list of available
  options.
  """
  @spec attach(:telemetry.event_prefix(), keyword) :: :ok
  def attach(plug_telemetry_event_prefix, options \\ [])
      when is_list(plug_telemetry_event_prefix) and is_list(options) do
    multiline? = get_config(options, :multiline, true)
    log_level = get_config(options, :log_level, :info)
    request_headers = get_config(options, :request_headers, [])
    response_headers = get_config(options, :response_headers, [])
    redacted_params = get_config(options, :redacted_params, [:password, :token, :secret])
    start_event = plug_telemetry_event_prefix ++ [:start]
    stop_event = plug_telemetry_event_prefix ++ [:stop]
    dispatch_event = get_config(options, :dispatch_event, [:plug, :router_dispatch, :start])

    cond do
      log_level != :none and log_level not in @log_levels ->
        raise ArgumentError,
              "expected :log_level to be #{Enum.join(Enum.map(@log_levels, &inspect/1), ", ")} " <>
                "or :none, got: " <> inspect(log_level)

      not is_boolean(multiline?) ->
        raise ArgumentError, "expected :multiline to be a boolean, got: " <> inspect(multiline?)

      not valid_header_mapping?(request_headers) ->
        raise ArgumentError,
              "expected :request_headers to be a keyword list that defines the mapping " <>
                "between Logger metadata keys (atoms) and request headers normalized to " <>
                "lowercase (strings), got: " <> unlimited_inspect(request_headers)

      not valid_header_mapping?(response_headers) ->
        raise ArgumentError,
              "expected :response_headers to be a keyword list that defines the mapping " <>
                "between Logger metadata keys (atoms) and response headers normalized to " <>
                "lowercase (strings), got: " <> unlimited_inspect(response_headers)

      not valid_redacted_params?(redacted_params) ->
        raise ArgumentError,
              "expected :redacted_params to be a list of atoms or strings, got: " <>
                unlimited_inspect(redacted_params)

      true ->
        base_config = %{
          log_level: log_level,
          multiline: multiline?,
          request_headers: request_headers,
          response_headers: response_headers,
          redacted_params: redacted_params
        }

        events = [
          start_event: start_event,
          stop_event: stop_event,
          dispatch_event: dispatch_event
        ]

        # Due to how anonymous functions are implemented in the Erlang VM,
        # it is best to avoid local function captures (`&handle_event/4`)
        # as event handlers to achieve the best performance.
        handler = &__MODULE__.handle_event/4

        for {event_type, event} when not is_nil(event) <- events do
          config = Map.put(base_config, event_type, event)

          case get_handler(event) do
            nil ->
              :telemetry.attach({__MODULE__, event}, event, handler, config)

            %{config: ^config} ->
              :noop

            _ ->
              raise ArgumentError,
                    "#{inspect(__MODULE__)} is already attached to the event #{inspect(event)}"
          end
        end

        :ok
    end
  end

  defp get_config(options, key, default_value) do
    Keyword.get_lazy(options, key, fn ->
      Keyword.get(Application.get_env(:plux, __MODULE__, []), key, default_value)
    end)
  end

  defp get_handler(event) do
    Enum.find(
      :telemetry.list_handlers([]),
      &match?(%{id: {__MODULE__, ^event}}, &1)
    )
  end

  @doc """
  Detaches the logger from all the events.
  """
  @spec detach :: :ok
  def detach do
    Enum.each(:telemetry.list_handlers([]), fn
      %{id: {__MODULE__, _} = handler_id} -> :telemetry.detach(handler_id)
      _ -> :noop
    end)
  end

  @doc false
  def handle_event(_, _, _, %{log_level: :none}) do
    :noop
  end

  def handle_event(event, _, %{conn: conn}, %{start_event: event} = config) do
    if config.multiline do
      request_metadata = get_logger_metadata_from_request(conn, config)
      Logger.log(config.log_level, fn -> format_request(conn) end, request_metadata)
    end
  end

  def handle_event(event, _, %{conn: conn}, %{dispatch_event: event} = config) do
    if config.multiline do
      request_metadata = get_logger_metadata_from_request(conn, config)
      params = get_params(conn, config)

      Logger.log(config.log_level, fn -> format_params(params) end, request_metadata)
    end
  end

  def handle_event(event, %{duration: duration}, %{conn: conn}, %{stop_event: event} = config) do
    duration_sec = System.convert_time_unit(duration, :native, :microsecond) / 1_000_000
    request_metadata = get_logger_metadata_from_request(conn, config)
    response_metadata = get_logger_metadata_from_response(conn, config)
    metadata = response_metadata ++ request_metadata ++ [response_time_seconds: duration_sec]

    if config.multiline do
      Logger.log(config.log_level, fn -> format_response(conn, duration) end, metadata)
    else
      params = get_params(conn, config)
      Logger.log(config.log_level, fn -> format_oneliner(conn, params, duration) end, metadata)
    end
  end

  defp format_oneliner(conn, params, duration) do
    [
      format_request(conn),
      " - ",
      format_response(conn, duration),
      " - ",
      format_params(params)
    ]
  end

  defp format_request(conn) do
    [conn.method, ?\s, conn.request_path]
  end

  defp format_params(params) do
    ["Parameters:", ?\s, unlimited_inspect(params)]
  end

  defp format_response(conn, duration) do
    [format_action(conn), ?\s, Integer.to_string(conn.status), " in ", format_duration(duration)]
  end

  defp format_duration(duration) do
    duration_usec = System.convert_time_unit(duration, :native, :microsecond)

    if duration_usec > 1000 do
      [:erlang.float_to_binary(duration_usec / 1000, [:compact, decimals: 4]), "ms"]
    else
      [Integer.to_string(duration_usec), "µs"]
    end
  end

  defp format_action(%{state: :set_chunked}), do: "Chunked"
  defp format_action(_), do: "Sent"

  defp get_params(conn, config) do
    case conn.params do
      %Plug.Conn.Unfetched{} -> "[UNFETCHED]"
      params -> redact_params(params, config.redacted_params)
    end
  end

  defp get_logger_metadata_from_request(conn, config) do
    get_header_fun = &Plug.Conn.get_req_header/2

    [
      request_ip: conn.remote_ip |> :inet.ntoa() |> to_string(),
      request_method: conn.method,
      request_scheme: conn.scheme,
      request_host: conn.host,
      request_port: conn.port,
      request_path: conn.request_path,
      request_header_accept: get_header(conn, "accept", get_header_fun),
      request_header_referer: get_header(conn, "referer", get_header_fun),
      request_header_user_agent: get_header(conn, "user-agent", get_header_fun),
      request_header_x_forwarded_for: get_header(conn, "x-forwarded-for", get_header_fun)
    ] ++ get_metadata_from_headers(conn, config.request_headers, get_header_fun)
  end

  defp get_logger_metadata_from_response(conn, config) do
    [
      response_status_code: conn.status
    ] ++ get_metadata_from_headers(conn, config.response_headers, &Plug.Conn.get_resp_header/2)
  end

  defp get_metadata_from_headers(conn, headers_mapping, get_header_fun) do
    Enum.flat_map(headers_mapping, fn {metadata_key, header_name} ->
      case get_header(conn, header_name, get_header_fun) do
        nil -> []
        header_value -> [{metadata_key, header_value}]
      end
    end)
  end

  defp get_header(conn, header_name, get_header_fun) do
    case get_header_fun.(conn, header_name) do
      [] ->
        nil

      [header_value] ->
        header_value

      header_values ->
        # According to RFC 2616: it MUST be possible to combine the multiple
        # header fields into one "field-name: field-value" pair, without changing
        # the semantics of the message, by appending each subsequent field-value
        # to the first, each separated by a comma.
        Enum.join(header_values, ",")
    end
  end

  defp valid_header_mapping?(header_mapping) do
    Keyword.keyword?(header_mapping) and
      Enum.all?(header_mapping, fn {_, value} -> lowercased_string?(value) end)
  end

  defp valid_redacted_params?(redacted_params) do
    is_list(redacted_params) and
      Enum.all?(redacted_params, &(is_binary(&1) or is_atom(&1)))
  end

  defp unlimited_inspect(value), do: inspect(value, printable_limit: :infinity, limit: :infinity)

  defp lowercased_string?(value), do: is_binary(value) and String.downcase(value) == value
end
