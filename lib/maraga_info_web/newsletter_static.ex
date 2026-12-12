defmodule MaragaInfoWeb.NewsletterStatic do
  @moduledoc """
  Serves `index.html` for hosted newsletter folders in `priv/static`.

  `Plug.Static` does not resolve directory indexes, so this rewrites the folder
  address before the request reaches it.
  """
  @behaviour Plug

  @folders ~w(ukatiba-newsletter-vol-5)

  @impl true
  def init(opts), do: opts

  @impl true
  def call(%Plug.Conn{path_info: [folder]} = conn, _opts) when folder in @folders,
    do: %{conn | path_info: [folder, "index.html"]}

  def call(conn, _opts), do: conn
end
