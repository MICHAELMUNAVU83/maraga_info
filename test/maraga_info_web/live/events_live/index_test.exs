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

  test "shows Instagram and TikTok sharing controls on an event", %{conn: conn} do
    {:ok, event} =
      MaragaInfo.Content.create_event(%{
        title: "Nairobi town hall",
        starts_at: ~U[2027-01-15 10:00:00Z],
        is_published: true
      })

    {:ok, _view, html} = live(conn, ~p"/events/#{event.id}")

    assert html =~ ~s(aria-label="Share on Instagram")
    assert html =~ ~s(aria-label="Share on TikTok")
  end
end
