defmodule MaragaInfoWeb.Admin.MediaLiveTest do
  use MaragaInfoWeb.ConnCase

  import Phoenix.LiveViewTest

  setup :register_and_log_in_user

  test "creates an album and opens it ready for uploads", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/admin/media/photos")

    view |> element("button", "Create album") |> render_click()

    view
    |> form("#folder-form-modal form", folder: %{name: "Western Kenya Tour"})
    |> render_submit()

    assert_patch(view, "/admin/media/photos?folder=Western+Kenya+Tour")
    assert has_element?(view, "h2", "Western Kenya Tour")
    assert has_element?(view, "button", "Add to this folder")

    view |> element("button", "Add to this folder") |> render_click()
    assert has_element?(view, ~s(input[name="media_item[media_folder_id]"]))
  end

  test "new photos are free-standing unless an album is selected", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/admin/media/photos")

    render_click(view, "new")

    assert has_element?(view, ~s(select[name="media_item[media_folder_id]"]))
    assert has_element?(view, "option", "No album — keep free-standing")
  end

  test "uploaded gallery video clears the required error", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/admin/media/videos")
    render_click(view, "new")

    html =
      view
      |> file_input("#media-form", :video, [
        %{name: "gallery-clip.mp4", content: "test video content", type: "video/mp4"}
      ])
      |> render_upload("gallery-clip.mp4")

    assert html =~ ~r{<video src="/uploads/.+\.mp4"}
    refute html =~ "A video file is required."

    [_, upload_url] = Regex.run(~r{<video src="(/uploads/.+\.mp4)"}, html)
    on_exit(fn -> File.rm(Path.join("priv/static", upload_url)) end)
  end
end
