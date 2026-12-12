defmodule MaragaInfo.Repo.Migrations.AddUkatibaNewsletterVolume5 do
  use Ecto.Migration

  def up do
    alter table(:posts) do
      add :embed_url, :string
    end

    # image_position_x 0 keeps the headline visible when cards crop the image.
    execute("""
    INSERT INTO posts
      (title, slug, category, newsletter_volume, embed_url, image_url,
       image_position_x, image_position_y, preview_text, seo_description,
       status, published_at, inserted_at, updated_at)
    VALUES
      ('Ukatiba Newsletter Volume 5',
       'ukatiba-newsletter-volume-5',
       'Newsletter',
       'Volume 05',
       'https://davidmaraga.info/ukatiba-newsletter-vol-5/',
       '/ukatiba-newsletter-vol-5/og-image.jpg',
       0, 50,
       'Electoral reforms are non-negotiable. We will not relent. Plus: your invitation to dine with CJ Maraga this December.',
       'Four mandatory reforms before August 2027, and your invitation to dine with CJ Maraga this December.',
       'published', NOW(), NOW(), NOW())
    """)
  end

  def down do
    execute("DELETE FROM posts WHERE slug = 'ukatiba-newsletter-volume-5'")

    alter table(:posts) do
      remove :embed_url
    end
  end
end
