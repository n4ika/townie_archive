class CreateTodos < ActiveRecord::Migration[8.1]
  # A player's to-do list for a save. A to-do is about one Sim, household, lot or world, or about the whole save when all four are empty.
  # If what it's about is deleted, the to-do stays, and it's about the whole save.
  def change
    create_table :todos do |t|
      t.references :game_save, null: false, foreign_key: { on_delete: :cascade }
      t.string :body, null: false
      t.string :kind, null: false, default: "play"
      t.datetime :done_at
      t.references :household, foreign_key: { on_delete: :nullify }
      t.references :sim, foreign_key: { on_delete: :nullify }
      t.references :save_lot, foreign_key: { on_delete: :nullify }
      t.references :world, foreign_key: { on_delete: :nullify }
      t.timestamps
    end
  end
end
