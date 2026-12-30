# Posts for the front page. The entries from the Updates page become the first ones.
class CreatePosts < ActiveRecord::Migration[8.1]
  class FirstPost < ActiveRecord::Base
    self.table_name = "posts"
  end

  UPDATES = [
    [ "2026-12-24", "Townie Archive is live",
      "Track households, Sims, lots, clubs, dynasties, and the mods and CC each save needs. Import from a spreadsheet, and export a backup any time." ],
    [ "2026-12-24", "Traits, skills and relationships",
      "Sims now have traits, skill levels and relationships. All three come along in imports and exports." ],
    [ "2026-12-24", "Bigger dashboard",
      "New cards for traits, skills, small businesses and rentals, \"Show all\" lists, and jump links to each section." ],
    [ "2026-12-25", "A new look, with photos and a guestbook",
      "The whole website looks like the old internet now. Add photos to your pages, pick a theme with your own colors, background and title letters, and sign the guestbook." ],
    [ "2026-12-26", "More themes, and a banner to match",
      "Change theme has four new colors, backgrounds, and title letters, including Cyberpunk, Clouds, and Neon. The banner now follows the theme you set, in light and dark mode." ]
  ].freeze

  def up
    create_table :posts do |t|
      t.string :title, null: false
      t.string :kind, null: false
      t.text :body, null: false, default: ""
      t.string :source_name
      t.string :source_url
      t.string :video_url
      t.boolean :favourite, null: false, default: false
      t.boolean :published, null: false, default: false
      t.date :published_on, null: false
      t.timestamps
    end
    add_index :posts, %i[published published_on]

    FirstPost.reset_column_information
    UPDATES.each { |day, title, body| FirstPost.create!(kind: "update", published: true, published_on: day, title: title, body: body) }
  end

  def down = drop_table(:posts)
end
