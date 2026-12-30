class AddSettingsToGameSaves < ActiveRecord::Migration[8.1]
  # How a player plays a save, from the game's own options. All optional.
  def change
    change_table :game_saves, bulk: true do |t|
      t.string :lifespan
      t.string :played_aging
      t.string :unplayed_aging
      t.integer :season_length
      t.string :neighborhood_stories
    end
  end
end
