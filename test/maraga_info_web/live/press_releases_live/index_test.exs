defmodule MaragaInfoWeb.PressReleasesLive.IndexTest do
  use MaragaInfoWeb.ConnCase, async: true

  import MaragaInfo.ContentFixtures
  import Phoenix.LiveViewTest

  test "renders a press release without an image block", %{conn: conn} do
    post =
      post_fixture(%{
        title: "Statement without a cover",
        category: MaragaInfo.Content.Post.press_release_category(),
        image_url: nil
      })

    {:ok, _view, html} = live(conn, ~p"/press-releases")

    assert html =~ "Statement without a cover"
    refute html =~ ~s(<img src="" alt="#{post.title}")
    refute html =~ ~s(alt="#{post.title}")
  end

  test "/media only presents published entries from the Maraga in the Media backend", %{
    conn: conn
  } do
    post_fixture(%{
      title: "David Maraga on the national conversation",
      category: MaragaInfo.Content.Post.media_invitation_category(),
      video_url: "https://www.youtube.com/watch?v=example"
    })

    post_fixture(%{
      title: "An unrelated press release",
      category: MaragaInfo.Content.Post.press_release_category()
    })

    post_fixture(%{
      title: "An unrelated blog post",
      category: "Blog"
    })

    {:ok, view, html} = live(conn, ~p"/media")

    assert html =~ "Maraga in the Media"
    assert has_element?(view, "article", "David Maraga on the national conversation")
    refute has_element?(view, "article", "An unrelated press release")
    refute has_element?(view, "article", "An unrelated blog post")
    refute html =~ "Media Gallery"
  end

  test "/media-invitations remains an alias for Maraga in the Media", %{conn: conn} do
    post_fixture(%{
      title: "David Maraga podcast appearance",
      category: MaragaInfo.Content.Post.media_invitation_category()
    })

    {:ok, _view, html} = live(conn, ~p"/media-invitations")

    assert html =~ "Maraga in the Media"
    assert html =~ "David Maraga podcast appearance"
  end

  test "embeds a media appearance video on its article page", %{conn: conn} do
    post =
      post_fixture(%{
        title: "David Maraga television interview",
        category: MaragaInfo.Content.Post.media_invitation_category(),
        video_url: "https://www.youtube.com/watch?v=XAZy5xHF9i0"
      })

    {:ok, _view, html} = live(conn, ~p"/blog/#{post.slug}")

    assert html =~ "https://www.youtube.com/embed/XAZy5xHF9i0"
    assert html =~ "David Maraga television interview video"
  end
end
