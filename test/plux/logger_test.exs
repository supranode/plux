defmodule Plux.LoggerTest do
  use ExUnit.Case, async: true
  use Plug.Test

  setup do
    on_exit(fn -> Plux.Logger.detach() end)
  end

  defmodule MultilinePlug do
    use Plug.Router

    require Logger

    plug Plug.Telemetry, event_prefix: [:multiline, :plug]
    plug :match
    plug :dispatch

    post "/multiline" do
      # Other Logger calls should not include the metadata of the request
      Logger.info("Logger.info/1 call at MultilinePlug")
      Plug.Conn.send_resp(conn, 200, "OK")
    end
  end

  test "logs the information of the request (multiline)" do
    Plux.Logger.attach(
      [:multiline, :plug],
      request_headers: [
        request_header: "req-header",
        duplicate_request_header: "dup-req-header",
        missing_request_header: "missing-req-header"
      ],
      response_headers: [
        response_header: "resp-header",
        duplicate_response_header: "dup-resp-header",
        missing_response_header: "missing-resp-header"
      ]
    )

    [message1, message2, message3, message4] =
      capture_log_lines(fn ->
        prepend_req_headers = fn %Plug.Conn{} = conn, req_headers ->
          %{conn | req_headers: req_headers ++ conn.req_headers}
        end

        conn(:post, "/multiline", %{"name" => "Fernando"})
        |> Plug.Conn.put_req_header("x-forwarded-for", "203.0.1.195, 70.41.3.18, 150.1.238.178")
        |> Plug.Conn.put_req_header("user-agent", "Mozilla/5.0 (Intel MacOS; v:2) Firefox/4.0")
        |> Plug.Conn.put_req_header("accept", "application/json")
        |> Plug.Conn.put_req_header("referer", "supranode")
        |> Plug.Conn.put_req_header("req-header", "req-hello")
        |> Plug.Conn.put_req_header("dup-req-header", "dup-req-hello-1")
        |> prepend_req_headers.([{"dup-req-header", "dup-req-hello-2"}])
        |> Plug.Conn.put_resp_header("resp-header", "resp-hello")
        |> Plug.Conn.put_resp_header("dup-resp-header", "dup-resp-hello-1")
        |> Plug.Conn.prepend_resp_headers([{"dup-resp-header", "dup-resp-hello-2"}])
        |> MultilinePlug.call([])
      end)

    assert message1 =~ "[info] POST /multiline"
    assert message1 =~ "request_scheme=http"
    assert message1 =~ "request_method=POST"
    assert message1 =~ "request_host=www.example.com"
    assert message1 =~ "request_port=80"
    assert message1 =~ "request_path=/multiline"
    assert message1 =~ "request_header_accept=application/json"
    assert message1 =~ "request_header_user_agent=Mozilla/5.0 (Intel MacOS; v:2) Firefox/4.0"
    assert message1 =~ "request_header_referer=supranode"
    assert message1 =~ "request_header_x_forwarded_for=203.0.1.195, 70.41.3.18, 150.1.238.178"
    assert message1 =~ "request_ip=127.0.0.1"
    assert message1 =~ "request_header=req-hello"
    assert message1 =~ "duplicate_request_header=dup-req-hello-2,dup-req-hello-1"
    refute message1 =~ "missing_response_header"
    refute message1 =~ "response_status_code"
    refute message1 =~ "response_time_seconds"
    refute message1 =~ "response_header"
    refute message1 =~ "duplicate_response_header"
    refute message1 =~ "missing_response_header"

    assert message2 =~ "[info] Parameters: %{\"name\" => \"Fernando\"}"
    assert message2 =~ "request_scheme=http"
    assert message2 =~ "request_method=POST"
    assert message2 =~ "request_host=www.example.com"
    assert message2 =~ "request_port=80"
    assert message2 =~ "request_path=/multiline"
    assert message2 =~ "request_header_accept=application/json"
    assert message2 =~ "request_header_user_agent=Mozilla/5.0 (Intel MacOS; v:2) Firefox/4.0"
    assert message2 =~ "request_header_referer=supranode"
    assert message2 =~ "request_header_x_forwarded_for=203.0.1.195, 70.41.3.18, 150.1.238.178"
    assert message2 =~ "request_ip=127.0.0.1"
    assert message2 =~ "request_header=req-hello"
    assert message2 =~ "duplicate_request_header=dup-req-hello-2,dup-req-hello-1"
    refute message2 =~ "missing_request_header"
    refute message2 =~ "response_status_code"
    refute message2 =~ "response_time_seconds"
    refute message2 =~ "response_header"
    refute message2 =~ "duplicate_response_header"
    refute message2 =~ "missing_response_header"

    # Other Logger calls should not include the metadata of the request
    assert message3 =~ "[info] Logger.info/1 call at MultilinePlug"
    refute message3 =~ "request_scheme"
    refute message3 =~ "request_method"
    refute message3 =~ "request_host"
    refute message3 =~ "request_port"
    refute message3 =~ "request_path"
    refute message3 =~ "request_header_accept"
    refute message3 =~ "request_header_user_agent"
    refute message3 =~ "request_header_referer"
    refute message3 =~ "request_header_x_forwarded_for"
    refute message3 =~ "requester_source_commit_id"
    refute message3 =~ "request_ip"
    refute message3 =~ "request_header"
    refute message3 =~ "duplicate_request_header"
    refute message3 =~ "missing_request_header"
    refute message3 =~ "response_status_code"
    refute message3 =~ "response_time_seconds"
    refute message3 =~ "response_header"
    refute message3 =~ "duplicate_response_header"
    refute message3 =~ "missing_response_header"

    assert message4 =~ "[info] Sent 200 in "
    assert message4 =~ "request_scheme=http"
    assert message4 =~ "request_method=POST"
    assert message4 =~ "request_host=www.example.com"
    assert message4 =~ "request_port=80"
    assert message4 =~ "request_path=/multiline"
    assert message4 =~ "request_header_accept=application/json"
    assert message4 =~ "request_header_user_agent=Mozilla/5.0 (Intel MacOS; v:2) Firefox/4.0"
    assert message4 =~ "request_header_referer=supranode"
    assert message4 =~ "request_header_x_forwarded_for=203.0.1.195, 70.41.3.18, 150.1.238.178"
    assert message4 =~ "request_ip=127.0.0.1"
    assert message4 =~ "request_header=req-hello"
    assert message4 =~ "duplicate_request_header=dup-req-hello-2,dup-req-hello-1"
    refute message4 =~ "missing_request_header"
    assert message4 =~ "response_status_code=200"
    assert message4 =~ "response_time_seconds"
    assert message4 =~ "response_header=resp-hello"
    assert message4 =~ "duplicate_response_header=dup-resp-hello-2,dup-resp-hello-1"
    refute message4 =~ "missing_response_header"
  end

  defmodule OnelinerPlug do
    use Plug.Router

    require Logger

    plug Plug.Telemetry, event_prefix: [:oneliner, :plug]
    plug :match
    plug :dispatch

    post "/oneliner" do
      # Other Logger calls should not include the metadata of the request
      Logger.info("Logger.info/1 call at OnelinerPlug")
      Plug.Conn.send_resp(conn, 200, "OK")
    end
  end

  test "logs the information of the request (oneliner)" do
    Plux.Logger.attach(
      [:oneliner, :plug],
      multiline: false,
      request_headers: [
        request_header: "req-header",
        duplicate_request_header: "dup-req-header",
        missing_request_header: "missing-req-header"
      ],
      response_headers: [
        response_header: "resp-header",
        duplicate_response_header: "dup-resp-header",
        missing_response_header: "missing-resp-header"
      ]
    )

    [message1, message2] =
      capture_log_lines(fn ->
        prepend_req_headers = fn %Plug.Conn{} = conn, req_headers ->
          %{conn | req_headers: req_headers ++ conn.req_headers}
        end

        conn(:post, "/oneliner", %{"name" => "Fernando"})
        |> Plug.Conn.put_req_header("x-forwarded-for", "203.0.1.195, 70.41.3.18, 150.1.238.178")
        |> Plug.Conn.put_req_header("user-agent", "Mozilla/5.0 (Intel MacOS; v:2) Firefox/4.0")
        |> Plug.Conn.put_req_header("accept", "application/json")
        |> Plug.Conn.put_req_header("referer", "supranode")
        |> Plug.Conn.put_req_header("req-header", "req-hello")
        |> Plug.Conn.put_req_header("dup-req-header", "dup-req-hello-1")
        |> prepend_req_headers.([{"dup-req-header", "dup-req-hello-2"}])
        |> Plug.Conn.put_resp_header("resp-header", "resp-hello")
        |> Plug.Conn.put_resp_header("dup-resp-header", "dup-resp-hello-1")
        |> Plug.Conn.prepend_resp_headers([{"dup-resp-header", "dup-resp-hello-2"}])
        |> OnelinerPlug.call([])
      end)

    # Other Logger calls should not include the metadata of the request
    assert message1 =~ "[info] Logger.info/1 call at OnelinerPlug"
    refute message1 =~ "request_scheme"
    refute message1 =~ "request_method"
    refute message1 =~ "request_host"
    refute message1 =~ "request_port"
    refute message1 =~ "request_path"
    refute message1 =~ "request_header_accept"
    refute message1 =~ "request_header_user_agent"
    refute message1 =~ "request_header_referer"
    refute message1 =~ "request_header_x_forwarded_for"
    refute message1 =~ "requester_source_commit_id"
    refute message1 =~ "request_ip"
    refute message1 =~ "request_header"
    refute message1 =~ "duplicate_request_header"
    refute message1 =~ "missing_request_header"
    refute message1 =~ "response_status_code"
    refute message1 =~ "response_time_seconds"
    refute message1 =~ "response_header"
    refute message1 =~ "duplicate_response_header"
    refute message1 =~ "missing_response_header"

    assert message2 =~ "[info] POST /oneliner - Sent 200 in "
    assert message2 =~ " - Parameters: %{\"name\" => \"Fernando\"}"
    assert message2 =~ "request_scheme=http"
    assert message2 =~ "request_method=POST"
    assert message2 =~ "request_host=www.example.com"
    assert message2 =~ "request_port=80"
    assert message2 =~ "request_path=/oneliner"
    assert message2 =~ "request_header_accept=application/json"
    assert message2 =~ "request_header_user_agent=Mozilla/5.0 (Intel MacOS; v:2) Firefox/4.0"
    assert message2 =~ "request_header_referer=supranode"
    assert message2 =~ "request_header_x_forwarded_for=203.0.1.195, 70.41.3.18, 150.1.238.178"
    assert message2 =~ "request_ip=127.0.0.1"
    assert message2 =~ "request_header=req-hello"
    assert message2 =~ "duplicate_request_header=dup-req-hello-2,dup-req-hello-1"
    refute message2 =~ "missing_request_header"
    assert message2 =~ "response_status_code=200"
    assert message2 =~ "response_time_seconds"
    assert message2 =~ "response_header=resp-hello"
    assert message2 =~ "duplicate_response_header=dup-resp-hello-2,dup-resp-hello-1"
    refute message2 =~ "missing_response_header"
  end

  defmodule SlashPlug do
    use Plug.Router

    plug Plug.Telemetry, event_prefix: [:slash, :plug]
    plug :match
    plug :dispatch

    get "/slash//slash/", do: Plug.Conn.send_resp(conn, 200, "OK")
  end

  test "logs paths with double slashes and trailing slash" do
    Plux.Logger.attach([:slash, :plug], multiline: false)

    assert [message] =
             capture_log_lines(fn ->
               SlashPlug.call(conn(:get, "/slash//slash/", %{}), [])
             end)

    assert message =~ "[info] GET /slash//slash/"
  end

  defmodule LogLevelPlug do
    use Plug.Router

    plug Plug.Telemetry, event_prefix: [:log_level, :plug]
    plug :match
    plug :dispatch

    get "/log-level", do: Plug.Conn.send_resp(conn, 200, "OK")
  end

  test "logs using the given log level" do
    Plux.Logger.attach([:log_level, :plug], log_level: :warning)

    assert [message1, message2, message3] =
             capture_log_lines(fn ->
               LogLevelPlug.call(conn(:get, "/log-level", %{}), [])
             end)

    assert message1 =~ "[warning] GET /log-level"
    assert message2 =~ "[warning] Parameters: %{}"
    assert message3 =~ "[warning] Sent 200"
  end

  defmodule DisabledPlug do
    use Plug.Router

    plug Plug.Telemetry, event_prefix: [:disabled, :plug]
    plug :match
    plug :dispatch

    get "/disabled", do: Plug.Conn.send_resp(conn, 200, "OK")
  end

  test "does not log if disabled" do
    Plux.Logger.attach([:disabled, :plug], log_level: :none)

    assert capture_log_lines(fn -> DisabledPlug.call(conn(:get, "/disabled"), []) end) == []
  end

  defmodule RedactedParamsPlug do
    use Plug.Router

    plug Plug.Telemetry, event_prefix: [:redacted_params, :plug]
    plug :match
    plug :dispatch

    get "/redacted-params", do: Plug.Conn.send_resp(conn, 200, "OK")
  end

  test "redacts parameters" do
    Plux.Logger.attach(
      [:redacted_params, :plug],
      redacted_params: [:secret, "Password"],
      multiline: false
    )

    params = %{
      "secret" => "This should be redacted",
      "MyPassword" => "This should be redacted too",
      "new_password" => "This should not be redacted, this option is case sensitive",
      "nested" => %{
        "nested_secret" => "This should be redacted too",
        "nested_field" => "0"
      }
    }

    [message] =
      capture_log_lines(fn ->
        RedactedParamsPlug.call(conn(:get, "/redacted-params", params), [])
      end)

    message =~ ~s("secret" => "[REDACTED]")
    message =~ ~s("MyPassword" => "[REDACTED]")
    message =~ ~s("new_password" => "This should not be redacted, this option is case sensitive")
    message =~ ~s("nested_secret" => "[REDACTED]")
    message =~ ~s("nested_field" => "0")
  end

  test "logs '[UNFETCHED]' if params are not fetched" do
    Plux.Logger.attach([:unfetched_params, :plug], dispatch_event: [:unfetched_params, :dispatch])

    [message] =
      capture_log_lines(fn ->
        :telemetry.execute([:unfetched_params, :dispatch], %{}, %{conn: conn(:get, "/")})
      end)

    assert message =~ ~s(Parameters: "[UNFETCHED]")
  end

  defmodule ChunkedPlug do
    use Plug.Router

    plug Plug.Telemetry, event_prefix: [:chunked, :plug]
    plug :match
    plug :dispatch

    get "/chunked", do: Plug.Conn.send_chunked(conn, 200)
  end

  test "logs 'Chunked' with chunked replies" do
    Plux.Logger.attach([:chunked, :plug])

    assert [message1, message2, message3] =
             capture_log_lines(fn ->
               ChunkedPlug.call(conn(:get, "/chunked", %{}), [])
             end)

    assert message1 =~ "[info] GET /chunked"
    assert message2 =~ "[info] Parameters: %{}"
    assert message3 =~ "[info] Chunked 200 in "
  end

  defmodule DurationPlug do
    use Plug.Router

    plug Plug.Telemetry, event_prefix: [:duration, :plug]
    plug :match
    plug :dispatch

    get "/fast", do: Plug.Conn.send_resp(conn, 200, "OK")
    get "/slow", do: Plug.Conn.send_resp(conn, 200, "#{:timer.sleep(2)}")
  end

  test "formats the duration of the request based on the order of magnitude" do
    Plux.Logger.attach([:duration, :plug], multiline: false)

    assert [message1] =
             capture_log_lines(fn ->
               DurationPlug.call(conn(:get, "/fast", %{}), [])
             end)

    if message1 =~ ~r"response_time_seconds=0.00\d" do
      assert message1 =~ ~r"\[info\] GET /fast - Sent 200 in \d\.\d+ms"
      assert message1 =~ ~r"response_time_seconds=0.00\d"
    else
      assert message1 =~ ~r"\[info\] GET /fast - Sent 200 in \d+µs"
      assert message1 =~ ~r"response_time_seconds=(0\.0000\d+|\d+\.\de-5)"
    end

    assert [message2] =
             capture_log_lines(fn ->
               DurationPlug.call(conn(:get, "/slow", %{}), [])
             end)

    assert message2 =~ ~r"\[info\] GET /slow - Sent 200 in \d\.\d+ms"
    assert message2 =~ ~r"response_time_seconds=0.00\d"
  end

  test "raises if the :log_level option is not valid" do
    message =
      "expected :log_level to be :emergency, :alert, :critical, :error, :warning, " <>
        ":notice, :info, :debug or :none, got: :invalid"

    assert_raise ArgumentError, message, fn ->
      Plux.Logger.attach([:raise, :plug], log_level: :invalid)
    end
  end

  test "raises if the :multiline option is not a boolean" do
    message = "expected :multiline to be a boolean, got: :invalid"

    assert_raise ArgumentError, message, fn ->
      Plux.Logger.attach([:raise, :plug], multiline: :invalid)
    end
  end

  test "raises if the :request_headers option is not a keyword list" do
    message =
      "expected :request_headers to be a keyword list that defines the mapping " <>
        "between Logger metadata keys (atoms) and request headers normalized to " <>
        "lowercase (strings), got: %{invalid: \"invalid\"}"

    assert_raise ArgumentError, message, fn ->
      Plux.Logger.attach([:raise, :plug], request_headers: %{invalid: "invalid"})
    end
  end

  test "raises if the values in the :request_headers option are not lowercased strings" do
    message =
      "expected :request_headers to be a keyword list that defines the mapping " <>
        "between Logger metadata keys (atoms) and request headers normalized to " <>
        "lowercase (strings), got: [invalid: \"INVALID\"]"

    assert_raise ArgumentError, message, fn ->
      Plux.Logger.attach([:raise, :plug], request_headers: [invalid: "INVALID"])
    end
  end

  test "raises if the :response_headers option is not a keyword list" do
    message =
      "expected :response_headers to be a keyword list that defines the mapping " <>
        "between Logger metadata keys (atoms) and response headers normalized to " <>
        "lowercase (strings), got: %{invalid: \"invalid\"}"

    assert_raise ArgumentError, message, fn ->
      Plux.Logger.attach([:raise, :plug], response_headers: %{invalid: "invalid"})
    end
  end

  test "raises if the values in the :response_headers option are not lowercased strings" do
    message =
      "expected :response_headers to be a keyword list that defines the mapping " <>
        "between Logger metadata keys (atoms) and response headers normalized to " <>
        "lowercase (strings), got: [invalid: \"INVALID\"]"

    assert_raise ArgumentError, message, fn ->
      Plux.Logger.attach([:raise, :plug], response_headers: [invalid: "INVALID"])
    end
  end

  test "raises if the :redacted_params option is not a list" do
    message = "expected :redacted_params to be a list of atoms or strings, got: nil"

    assert_raise ArgumentError, message, fn ->
      Plux.Logger.attach([:raise, :plug], redacted_params: nil)
    end
  end

  test "raises if the :redacted_params option is not a list of atoms or strings" do
    message = "expected :redacted_params to be a list of atoms or strings, got: [0]"

    assert_raise ArgumentError, message, fn ->
      Plux.Logger.attach([:raise, :plug], redacted_params: [0])
    end
  end

  test "raises if it is already attached to any of the telemetry events" do
    Plux.Logger.attach([:raise, :plug], dispatch_event: nil, log_level: :info)

    error_message = "Plux.Logger is already attached to the event [:raise, :plug, :start]"

    assert_raise ArgumentError, error_message, fn ->
      Plux.Logger.attach([:raise, :plug], dispatch_event: nil, log_level: :debug)
    end
  end

  test "raises if it is already attached to the dispatch event" do
    Plux.Logger.attach([:ok, :plug1], dispatch_event: [:raise, :dispatch], log_level: :info)

    error_message = "Plux.Logger is already attached to the event [:raise, :dispatch]"

    assert_raise ArgumentError, error_message, fn ->
      Plux.Logger.attach([:ok, :plug2], dispatch_event: [:raise, :dispatch], log_level: :debug)
    end
  end

  test "does not raise if it is already attached to the event but with the same configuration" do
    Plux.Logger.attach([:ok, :plug])
    Plux.Logger.attach([:ok, :plug])
  end

  defp capture_log_lines(fun) do
    fun
    |> ExUnit.CaptureLog.capture_log()
    |> String.split("\n", trim: true)
  end
end
