class CreateHolidays < ActiveRecord::Migration[8.1]
  # The holidays a player plans in a save's calendar. They repeat every year, like the game's.
  def change
    create_table :holidays do |t|
      t.references :game_save, null: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.string :season, null: false
      t.integer :day, null: false
      t.string :day_off, null: false, default: "everyone"
      t.string :traditions, array: true, null: false, default: []
      t.text :own_traditions
      t.text :notes
      t.timestamps
    end
  end
end
