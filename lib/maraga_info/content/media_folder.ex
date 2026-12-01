defmodule MaragaInfo.Content.MediaFolder do
  use Ecto.Schema
  import Ecto.Changeset

  @media_types ~w(photo video)

  schema "media_folders" do
    field :name, :string
    field :media_type, :string
    has_many :media_items, MaragaInfo.Content.MediaItem

    timestamps(type: :utc_datetime)
  end

  def changeset(folder, attrs) do
    folder
    |> cast(attrs, [:name, :media_type])
    |> update_change(:name, &String.trim/1)
    |> validate_required([:name, :media_type])
    |> validate_length(:name, min: 2, max: 80)
    |> validate_inclusion(:media_type, @media_types)
    |> unique_constraint([:media_type, :name], name: :media_folders_media_type_name_index)
  end
end
