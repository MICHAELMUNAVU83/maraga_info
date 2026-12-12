defmodule MaragaInfo.Content.Post do
  use Ecto.Schema
  import Ecto.Changeset

  alias MaragaInfo.Accounts.User
  alias MaragaInfo.Content.PostSection

  @general_categories ["Latest News", "Analysis", "Op-Ed", "Explainer"]
  @newsletter_category "Newsletter"
  @press_release_category "Press Releases"
  @media_invitation_category "Media Invitations"
  @blog_category "Blog"
  @special_categories [
    @newsletter_category,
    @press_release_category,
    @media_invitation_category,
    @blog_category
  ]
  @canva_embed_regex ~r{^https://(www\.)?canva\.com/design/[^/]+/[^/]+/view}

  @doc "The category whose posts carry a Canva embed."
  def newsletter_category, do: @newsletter_category

  def press_release_category, do: @press_release_category
  def media_invitation_category, do: @media_invitation_category
  def blog_category, do: @blog_category
  def general_categories, do: @general_categories
  def special_categories, do: @special_categories
  def all_categories, do: @general_categories ++ @special_categories

  schema "posts" do
    field :title, :string
    field :category, :string
    field :body, :string
    field :preview_text, :string
    field :slug, :string
    field :seo_description, :string
    field :image_url, :string
    field :video_url, :string
    field :image_position_x, :integer, default: 50
    field :image_position_y, :integer, default: 50
    field :canva_embed_url, :string
    field :newsletter_volume, :string
    # Address of a self-hosted interactive newsletter, shown in an iframe. Set by
    # migration alongside the hosted files, so it is not cast from admin input.
    field :embed_url, :string
    field :status, Ecto.Enum, values: [:draft, :published], default: :draft
    field :published_at, :utc_datetime
    field :is_featured, :boolean, default: false
    belongs_to :author, User, foreign_key: :user_id

    embeds_many :sections, PostSection, on_replace: :delete

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(post, attrs) do
    post
    |> cast(attrs, [
      :title,
      :slug,
      :category,
      :seo_description,
      :image_url,
      :video_url,
      :image_position_x,
      :image_position_y,
      :canva_embed_url,
      :newsletter_volume,
      :body,
      :preview_text,
      :status,
      :published_at,
      :is_featured,
      :user_id
    ])
    |> cast_embed(:sections, with: &PostSection.changeset/2)
    |> validate_required([
      :category,
      :status
    ])
    |> validate_title_required()
    |> validate_length(:title, max: 160)
    |> validate_length(:category, max: 80)
    |> validate_length(:preview_text, max: 500)
    |> validate_length(:newsletter_volume, max: 80)
    |> validate_format(:image_url, ~r/^(\/|https?:\/\/)/,
      message: "must start with /, http://, or https://"
    )
    |> validate_format(:video_url, ~r/^(\/|https?:\/\/)/,
      message: "must start with /, http://, or https://"
    )
    |> validate_number(:image_position_x,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_number(:image_position_y,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_canva_embed()
    |> validate_newsletter_volume()
    |> put_slug()
    |> validate_format(:slug, ~r/^[a-z0-9]+(?:-[a-z0-9]+)*$/,
      message: "must use lowercase letters, numbers, and hyphens only"
    )
    |> maybe_put_published_at()
    |> unique_constraint(:slug)
    |> foreign_key_constraint(:user_id)
  end

  @doc "Returns the saved focal position as an inline CSS declaration."
  def image_position_style(%__MODULE__{} = post) do
    x = post.image_position_x || 50
    y = post.image_position_y || 50
    "object-position: #{x}% #{y}%"
  end

  # Canva embeds are optional for newsletters, but a supplied link must be valid.
  # Other categories ignore the field entirely.
  defp validate_canva_embed(changeset) do
    if get_field(changeset, :category) == @newsletter_category do
      validate_format(changeset, :canva_embed_url, @canva_embed_regex,
        message: "must be a Canva embed link (e.g. https://www.canva.com/design/.../view?embed)"
      )
    else
      changeset
    end
  end

  # The title is required for every category except press releases, where it
  # may be left blank.
  defp validate_title_required(changeset) do
    if get_field(changeset, :category) == @press_release_category do
      changeset
    else
      validate_required(changeset, [:title])
    end
  end

  defp validate_newsletter_volume(changeset) do
    if get_field(changeset, :category) == @newsletter_category do
      validate_required(changeset, [:newsletter_volume])
    else
      changeset
    end
  end

  @doc """
  Returns true when the given string looks like a Canva design embed link.
  """
  def canva_embed_url?(nil), do: false

  def canva_embed_url?(url) when is_binary(url),
    do: Regex.match?(@canva_embed_regex, String.trim(url))

  @doc """
  Normalises a Canva design link into an embeddable iframe `src` by ensuring
  the `?embed` query parameter is present. Returns nil for non-Canva links.
  """
  def canva_embed_src(url) when is_binary(url) do
    url = String.trim(url)

    cond do
      not canva_embed_url?(url) -> nil
      String.contains?(url, "embed") -> url
      String.contains?(url, "?") -> url <> "&embed"
      true -> url <> "?embed"
    end
  end

  def canva_embed_src(_), do: nil

  @doc """
  Returns a short plain-text preview for cards and listings, derived from the
  post body (or the first non-empty section when there's no fallback body).
  """
  def summary(%__MODULE__{} = post, max \\ 180) do
    post
    |> summary_source()
    |> case do
      nil ->
        ""

      text ->
        text
        |> strip_formatting()
        |> String.replace(~r/\s+/u, " ")
        |> String.trim()
        |> truncate(max)
    end
  end

  defp summary_source(%__MODULE__{} = post) do
    presence(post.preview_text) || presence(post.body) || first_section_body(post.sections) ||
      presence(post.seo_description) || first_section_heading(post.sections)
  end

  defp first_section_body(sections) when is_list(sections) do
    Enum.find_value(sections, fn section -> presence(section.body) end)
  end

  defp first_section_body(_), do: nil

  defp first_section_heading(sections) when is_list(sections) do
    Enum.find_value(sections, fn section -> presence(section.heading) end)
  end

  defp first_section_heading(_), do: nil

  defp presence(text) when is_binary(text) do
    if String.trim(text) == "", do: nil, else: text
  end

  defp presence(_), do: nil

  defp strip_formatting(text) do
    if Regex.match?(~r|</?[a-zA-Z][^>]*>|, text) do
      case Floki.parse_fragment(text) do
        {:ok, tree} -> Floki.text(tree, sep: " ")
        _ -> text
      end
    else
      text
      |> String.replace(~r/\{\{\/?(?:color|highlight|align)(?::[a-z-]+)?\}\}/u, "")
      |> String.replace(~r/\*\*(.+?)\*\*/s, "\\1")
      |> String.replace(~r/\+\+(.+?)\+\+/s, "\\1")
      |> String.replace(~r/_(.+?)_/s, "\\1")
      |> String.replace(~r/==(.+?)==/s, "\\1")
    end
  end

  defp truncate(text, max) when byte_size(text) <= max, do: text

  defp truncate(text, max) do
    text
    |> String.slice(0, max)
    |> String.replace(~r/\s+\S*$/u, "")
    |> Kernel.<>("…")
  end

  defp put_slug(changeset) do
    title = get_field(changeset, :title)
    slug = get_field(changeset, :slug)

    cond do
      is_binary(slug) and String.trim(slug) != "" ->
        put_change(changeset, :slug, slugify(slug))

      is_binary(title) and String.trim(title) != "" ->
        put_change(changeset, :slug, slugify(title))

      true ->
        changeset
    end
  end

  defp maybe_put_published_at(changeset) do
    if get_field(changeset, :status) == :published && is_nil(get_field(changeset, :published_at)) do
      put_change(changeset, :published_at, DateTime.utc_now() |> DateTime.truncate(:second))
    else
      changeset
    end
  end

  defp slugify(value) do
    value
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/u, "-")
    |> String.trim("-")
  end
end
