defmodule Plux.HTMLTest do
  use ExUnit.Case, async: true
  use Plug.Test

  import Plux.HTML, only: [html_escape: 1]

  test "html_escape/1 escapes HTML" do
    assert html_escape("") == ""
    assert html_escape("hello") == "hello"
    assert html_escape("<hello") == "&lt;hello"
    assert html_escape("<hello>") == "&lt;hello&gt;"
    assert html_escape("Hello & co") == "Hello &amp; co"
    assert html_escape("\"hello\"") == "&quot;hello&quot;"
    assert html_escape("<hi>I'm Fernando</hi>") == "&lt;hi&gt;I&#39;m Fernando&lt;/hi&gt;"
    assert html_escape("<math>1 > 2</math>") == "&lt;math&gt;1 &gt; 2&lt;/math&gt;"
  end
end
