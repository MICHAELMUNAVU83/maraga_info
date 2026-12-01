defmodule MaragaInfo.Repo.Migrations.AddOptionalFolderToMediaItems do
  use Ecto.Migration

  def change do
    alter table(:media_items) do
      add :media_folder_id, references(:media_folders, on_delete: :nilify_all)
    end

    create index(:media_items, [:media_folder_id])
  end
end
