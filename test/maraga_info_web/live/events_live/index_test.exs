defmodule MaragaInfoWeb.EventsLive.IndexTest do
  use MaragaInfoWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "shows published past events in an archive", %{conn: conn} do
    {:ok, _event} =
      MaragaInfo.Content.create_event(%{
        title: "Past town hall",
        starts_at: ~U[2025-01-15 10:00:00Z],
        location: "Nairobi",
        is_published: true
      })

    {:ok, view, html} = live(conn, ~p"/events")

    assert has_element?(view, "h2", "Past Events")
    assert html =~ "Past town hall"
    assert html =~ "1 archived"
  end
end
