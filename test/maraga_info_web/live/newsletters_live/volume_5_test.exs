defmodule MaragaInfoWeb.NewslettersLive.Volume5Test do
  use MaragaInfoWeb.ConnCase, async: true

  import MaragaInfo.ContentFixtures
  import Phoenix.LiveViewTest

  alias MaragaInfo.Content

  @slug "ukatiba-newsletter-volume-5"

  test "the hosted folder serves its page and share image", %{conn: conn} do
    for path <- ["/ukatiba-newsletter-vol-5/", "/ukatiba-newsletter-vol-5"] do
      response = get(conn, path)
      assert response(response, 200) =~ "<title>Ukatiba Newsletter, Volume 5</title>"
      # The page is framed from davidmaraga.com, a different origin.
      assert get_resp_header(response, "x-frame-options") == []
    end

    assert conn |> get("/ukatiba-newsletter-vol-5/og-image.jpg") |> response(200)
  end

  test "is listed above older newsletters", %{conn: conn} do
    post_fixture(%{
      title: "Older issue",
      category: "Newsletter",
      newsletter_volume: "Volume 04",
      published_at: ~U[2026-08-26 00:00:00Z]
    })

    assert [%{slug: @slug} | _] = Content.list_published_newsletters()

    {:ok, _view, html} = live(conn, ~p"/newsletters")
    assert html =~ "Ukatiba Newsletter Volume 5"
  end

  test "the post embeds the hosted newsletter", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/blog/#{@slug}")

    src = "https://davidmaraga.info/ukatiba-newsletter-vol-5/"
    assert has_element?(view, ~s(iframe[src="#{src}"][allow="clipboard-write; fullscreen"]))
    assert has_element?(view, ~s(a[href="#{src}"]), "Open full screen")
  end
end
