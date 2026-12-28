defmodule SquidRunWeb.PageControllerTest do
  use SquidRunWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "Squid Run"
  end
end
