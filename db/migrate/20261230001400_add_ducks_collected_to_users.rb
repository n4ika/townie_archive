# How many ducks a player has clicked. It doesn't do anything.
class AddDucksCollectedToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :ducks_collected, :integer, null: false, default: 0
  end
end
