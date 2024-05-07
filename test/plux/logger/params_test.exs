defmodule Plux.Logger.ParamsTest do
  use ExUnit.Case, async: true

  alias Plux.Logger.Params

  doctest Plux.Logger.Params

  defmodule User do
    defstruct [:name, :password]
  end

  test "redact_params/1 redacts the params" do
    params = %{
      "secret" => "This should be redacted",
      "MyPassword" => "This should be redacted too",
      "new_password" => "This should not be redacted, this option is case sensitive",
      "nested" => [
        %{
          "nested_secret" => "This should be redacted too",
          "nested_field" => "0"
        }
      ]
    }

    assert Params.redact_params(params, ["secret", "Password"]) == %{
             "secret" => "[REDACTED]",
             "MyPassword" => "[REDACTED]",
             "new_password" => "This should not be redacted, this option is case sensitive",
             "nested" => [
               %{
                 "nested_secret" => "[REDACTED]",
                 "nested_field" => "0"
               }
             ]
           }
  end

  test "redact_params/2 matches both string and atom keys" do
    params = %{:secret => "secret", "password" => "This should be redacted"}

    assert Params.redact_params(params, ["secret", :password]) == %{
             :secret => "[REDACTED]",
             "password" => "[REDACTED]"
           }
  end

  test "redact_params/2 works with structs" do
    utc_now = DateTime.utc_now()

    params = %{
      "now" => utc_now,
      "user" => %User{name: "Fer", password: "This should be redacted"},
      "nested" => [
        %{
          "nested_user" => %User{name: "Vero", password: "This should be redacted too"}
        }
      ]
    }

    assert Params.redact_params(params, ["password"]) == %{
             "now" => utc_now,
             "user" => %User{name: "Fer", password: "[REDACTED]"},
             "nested" => [
               %{
                 "nested_user" => %User{name: "Vero", password: "[REDACTED]"}
               }
             ]
           }
  end

  test "redact_params/2 works with keyword lists" do
    params = %{
      "keyword" => [password: "This should be redacted"],
      "nested" => [
        %{
          "nested_keyword" => [password: "This should be redacted too"]
        }
      ]
    }

    assert Params.redact_params(params, ["password"]) == %{
             "keyword" => [password: "[REDACTED]"],
             "nested" => [
               %{
                 "nested_keyword" => [password: "[REDACTED]"]
               }
             ]
           }
  end

  test "redact_params/2 raises if the first argument is not a map" do
    assert_raise FunctionClauseError, ~r[redact_params/2], fn ->
      Params.redact_params(:invalid, [])
    end
  end

  test "redact_params/2 raises if the second argument is not a list" do
    assert_raise FunctionClauseError, ~r[redact_params/2], fn ->
      Params.redact_params(%{}, :invalid)
    end
  end

  test "redact_params/2 raises if the second argument is not a list of strings or atoms" do
    assert_raise FunctionClauseError, fn ->
      Params.redact_params(%{}, [0])
    end
  end
end
