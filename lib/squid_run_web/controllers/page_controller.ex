defmodule SquidRunWeb.PageController do
  use SquidRunWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
