defmodule Plux.Parsers.OctetStreamTest do
  use ExUnit.Case, async: true
  use Plug.Test

  @length 100
  @file_threshold_length 25
  @read_length 10

  defmodule OctetStreamPlug do
    use Plug.Router

    alias Plux.Parsers.OctetStreamTest

    @octet_stream_options [
      length: Module.get_attribute(OctetStreamTest, :length),
      file_threshold_length: Module.get_attribute(OctetStreamTest, :file_threshold_length),
      read_length: Module.get_attribute(OctetStreamTest, :read_length),
      read_timeout: 10,
      body_param: :data
    ]

    plug Plug.Parsers, parsers: [{Plux.Parsers.OctetStream, @octet_stream_options}]
    plug :match
    plug :dispatch

    post "/", do: conn
  end

  defmodule ReadBodySequenceAdapter do
    alias Plux.Parsers.OctetStreamTest

    # Assert the options passed when reading the body.
    @read_body_options [
      length: Module.get_attribute(OctetStreamTest, :read_length),
      read_length: Module.get_attribute(OctetStreamTest, :read_length),
      read_timeout: 10
    ]

    def read_req_body([{:ok, data} | rest], @read_body_options), do: {:ok, data, rest}
    def read_req_body([{:more, data} | rest], @read_body_options), do: {:more, data, rest}
    def read_req_body([{:error, error}], @read_body_options), do: {:error, error}
  end

  test "does not parse the body of requests where the 'content-type' is " <>
         "not 'application/octet-stream'" do
    assert_raise Plug.Parsers.UnsupportedMediaTypeError, fn ->
      conn(:post, "/", ~s(%{"test":true}))
      |> Plug.Conn.put_req_header("content-type", "application/json")
      |> OctetStreamPlug.call([])
    end
  end

  test "returns a binary if the body does not exceed :file_threshold_length" do
    for body <- [rand_bytes(@read_length - 1), rand_bytes(@file_threshold_length)] do
      conn =
        conn(:post, "/", body)
        |> Plug.Conn.put_req_header("content-type", "application/octet-stream")
        |> OctetStreamPlug.call([])

      assert conn.body_params == %{"data" => body}
    end
  end

  test "returns a File.Stream if the body exceeds :file_threshold_length" do
    for body <- [rand_bytes(@file_threshold_length + 1), rand_bytes(@length)] do
      conn =
        conn(:post, "/", body)
        |> Plug.Conn.put_req_header("content-type", "application/octet-stream")
        |> OctetStreamPlug.call([])

      assert %{"data" => file_stream} = conn.body_params
      assert File.read!(file_stream.path) == body
    end
  end

  test "raises an error if the body is too large" do
    read_body_sequences = [
      # Body larger on first read
      [{:ok, rand_bytes(@length + 1)}],
      [{:more, rand_bytes(@length + 1)}],
      # Body larger at subsequente read (binary)
      [
        {:more, rand_bytes(@file_threshold_length - 1)},
        {:ok, rand_bytes(@length - @file_threshold_length + 2)}
      ],
      [
        {:more, rand_bytes(@file_threshold_length - 1)},
        {:more, rand_bytes(@length - @file_threshold_length + 2)}
      ],
      # Body larger at subsequente read (file)
      [
        {:more, rand_bytes(@file_threshold_length + 1)},
        {:ok, rand_bytes(@length - @file_threshold_length)}
      ],
      [
        {:more, rand_bytes(@file_threshold_length + 1)},
        {:more, rand_bytes(@length - @file_threshold_length - 1)},
        {:ok, rand_bytes(1)}
      ],
      [
        {:more, rand_bytes(@file_threshold_length + 1)},
        {:more, rand_bytes(@length - @file_threshold_length - 1)},
        {:more, rand_bytes(1)}
      ]
    ]

    for read_body_sequence <- read_body_sequences do
      assert_raise Plug.Parsers.RequestTooLargeError, fn ->
        conn(:post, "/", "")
        |> Plug.Conn.put_req_header("content-type", "application/octet-stream")
        |> Map.put(:adapter, {ReadBodySequenceAdapter, read_body_sequence})
        |> OctetStreamPlug.call([])
      end
    end
  end

  test "raises an error if the body is too large ('content-length' header)" do
    assert_raise Plug.Parsers.RequestTooLargeError, fn ->
      # Set the body to "" to assert that the 'content-length' header is
      # checked first.
      conn(:post, "/", "")
      |> Plug.Conn.put_req_header("content-type", "application/octet-stream")
      |> Plug.Conn.put_req_header("content-length", "#{@length + 1}")
      |> OctetStreamPlug.call([])
    end
  end

  test "raises an error if there is a timeout while reading the body" do
    read_body_sequences = [
      # Timeout at first read
      [{:error, :timeout}],
      # Timeout at subsequente read (binary)
      [{:more, rand_bytes(@file_threshold_length)}, {:error, :timeout}],
      # Timeout at subsequente read (file)
      [{:more, rand_bytes(@file_threshold_length + 1)}, {:error, :timeout}]
    ]

    for read_body_sequence <- read_body_sequences do
      assert_raise Plug.TimeoutError, fn ->
        conn(:post, "/")
        |> Plug.Conn.put_req_header("content-type", "application/octet-stream")
        |> Map.put(:adapter, {ReadBodySequenceAdapter, read_body_sequence})
        |> OctetStreamPlug.call([])
      end
    end
  end

  test "raises an error if there is an error while reading the body" do
    read_body_sequences = [
      # Error at first read
      [{:error, :closed}],
      # Error at subsequente read (binary)
      [{:more, rand_bytes(@file_threshold_length)}, {:error, :closed}],
      # Error at subsequente read (file)
      [{:more, rand_bytes(@file_threshold_length + 1)}, {:error, :closed}]
    ]

    for read_body_sequence <- read_body_sequences do
      assert_raise Plug.BadRequestError, fn ->
        conn(:post, "/")
        |> Plug.Conn.put_req_header("content-type", "application/octet-stream")
        |> Map.put(:adapter, {ReadBodySequenceAdapter, read_body_sequence})
        |> OctetStreamPlug.call([])
      end
    end
  end

  test "raises an error if :length, :file_threshold_length, :read_length, or :read_timeout " <>
         "are not positive integers" do
    for option <- [:length, :file_threshold_length, :read_length, :read_timeout],
        value <- [nil, 0, -10] do
      msg = "#{inspect(option)} option for Plux.Parsers.OctetStream must be a positive integer"

      assert_raise ArgumentError, msg, fn ->
        Plux.Parsers.OctetStream.init([{option, value}])
      end
    end
  end

  test "raises an error if :body_param is not an atom or a string" do
    msg = ":body_param option for Plux.Parsers.OctetStream must be an atom or a string"

    assert_raise ArgumentError, msg, fn ->
      Plux.Parsers.OctetStream.init(body_param: 1)
    end
  end

  test "raises an error if :read_length is greater than :length" do
    msg = ":length option for Plux.Parsers.OctetStream must be greater or equal to :read_length"

    assert_raise ArgumentError, msg, fn ->
      Plux.Parsers.OctetStream.init(length: 1, read_length: 2)
    end
  end

  defp rand_bytes(length), do: :crypto.strong_rand_bytes(length)
end
