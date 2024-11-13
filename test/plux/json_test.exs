defmodule Plux.JSONTest do
  use ExUnit.Case, async: true
  use Plug.Test

  import Plug.Conn, only: [get_resp_header: 2, put_status: 2]
  import Plux.JSON, only: [json: 2, json: 3]

  test "json/2 sends a JSON response" do
    conn = json(conn(:get, "/"), %{id: 1, status: :succeeded})
    assert conn.status == 200
    assert conn.resp_body == "{\"id\":1,\"status\":\"succeeded\"}"
    assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]
    refute conn.halted
  end

  test "json/2 does not override the status" do
    conn = json(put_status(conn(:get, "/"), :not_found), %{message: "Not Found"})
    assert conn.status == 404
    assert conn.resp_body == "{\"message\":\"Not Found\"}"
    assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]
    refute conn.halted
  end

  test "json/3 sends a JSON response" do
    conn = json(conn(:get, "/"), :not_found, %{error: :not_found, message: "Not Found"})
    assert conn.status == 404
    assert conn.resp_body == "{\"error\":\"not_found\",\"message\":\"Not Found\"}"
    assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]
    refute conn.halted
  end

  test "json/3 overrides the status" do
    conn = json(put_status(conn(:get, "/"), :bad_request), :not_found, %{message: "Not Found"})
    assert conn.status == 404
    assert conn.resp_body == "{\"message\":\"Not Found\"}"
    assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]
    refute conn.halted
  end
end
