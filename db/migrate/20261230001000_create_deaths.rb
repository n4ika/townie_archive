class CreateDeaths < ActiveRecord::Migration[8.1]
  # How a Sim or pet died, and where they're laid to rest. Each has at most one.
  def change
    create_table :deaths do |t|
      t.references :sim, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.references :pet, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.string :cause, null: false
      t.string :happened
      t.boolean :ghost, null: false, default: false
      t.string :resting_place
      t.references :save_lot, foreign_key: { on_delete: :nullify }
      t.text :note
      # How things were before, for bringing them back
      t.references :household, foreign_key: { on_delete: :nullify }
      t.references :relationship, foreign_key: { on_delete: :nullify }
      t.string :former_life_state
      t.timestamps

      t.check_constraint "num_nonnulls(sim_id, pet_id) = 1", name: "deaths_sim_or_pet"
    end

    # Its name had a typo. Changing it here keeps it on the Sims who have it.
    reversible do |direction|
      direction.up { execute "UPDATE traits SET name = 'Death by Poison' WHERE name = 'Death by Poision'" }
    end
  end
end
