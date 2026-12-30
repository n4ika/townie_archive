# Who made a Sim, household or lot. Mods and CC already have this.
class AddCreatorToSimsHouseholdsAndLots < ActiveRecord::Migration[8.1]
  def change
    add_column :sims, :creator, :string
    add_column :households, :creator, :string
    add_column :save_lots, :creator, :string
  end
end
