defmodule MaragaInfoWeb.Admin.HomePageLiveTest do
  use MaragaInfoWeb.ConnCase

  import Phoenix.LiveViewTest

  alias MaragaInfo.Content

  setup :register_and_log_in_user

  test "repositions a hero slide and applies the focal point on the public home page", %{
    conn: conn
  } do
    image_url = "/images/hero-focal-point-test.jpg"

    Content.upsert_settings(%{
      "home.hero.bg_images" => Jason.encode!([image_url])
    })

    {:ok, view, html} = live(conn, ~p"/admin/pages/home")

    assert html =~ "Drag the image to choose the visible area"
    assert has_element?(view, "#hero-image-position-0[phx-hook=ImagePositionEditor]")

    render_hook(view, "update_hero_position", %{"index" => "0", "x" => 24, "y" => 76})

    assert %{"home.hero.bg_images" => saved_images} =
             Content.list_settings_map("home.hero.bg_images")

    assert [%{"url" => ^image_url, "x" => 24, "y" => 76}] = Jason.decode!(saved_images)

    {:ok, _public_view, public_html} = live(conn, ~p"/")

    assert public_html =~ "background-position: 24% 76%"
    assert public_html =~ image_url
  end
end
