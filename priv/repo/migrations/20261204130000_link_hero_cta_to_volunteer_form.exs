defmodule MaragaInfo.Repo.Migrations.LinkHeroCtaToVolunteerForm do
  use Ecto.Migration

  def up do
    execute("""
    INSERT INTO site_settings (key, value, inserted_at, updated_at)
    VALUES ('home.hero.cta2_href', '#volunteer', NOW(), NOW())
    ON CONFLICT (key)
    DO UPDATE SET value = '#volunteer', updated_at = NOW()
    """)
  end

  def down do
    execute("""
    UPDATE site_settings
    SET value = 'https://www.iebc.or.ke/iebc/?constituency', updated_at = NOW()
    WHERE key = 'home.hero.cta2_href' AND value = '#volunteer'
    """)
  end
end
