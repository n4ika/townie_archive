# Whether a player is still playing a household. Everyone starts as Playing.
class AddStatusToHouseholds < ActiveRecord::Migration[8.1]
  def change
    add_column :households, :status, :string, default: "playing", null: false
  end
end
