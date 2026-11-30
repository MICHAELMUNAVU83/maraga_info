defmodule MaragaInfo.Repo.Migrations.CreateMediaFolders do
  use Ecto.Migration

  def change do
    create table(:media_folders) do
      add :name, :string, null: false
      add :media_type, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:media_folders, [:media_type, :name])
  end
end
