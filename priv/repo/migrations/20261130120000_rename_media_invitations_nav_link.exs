defmodule MaragaInfo.Repo.Migrations.RenameMediaInvitationsNavLink do
  use Ecto.Migration

  def up do
    execute("""
    UPDATE nav_links
    SET label = 'Maraga in the Media', updated_at = NOW()
    WHERE label = 'Media Invitations' AND href = '/media-invitations'
    """)
  end

  def down do
    execute("""
    UPDATE nav_links
    SET label = 'Media Invitations', updated_at = NOW()
    WHERE label = 'Maraga in the Media' AND href = '/media-invitations'
    """)
  end
end
