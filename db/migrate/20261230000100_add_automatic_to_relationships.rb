# Marks relationships the website worked out, such as a grandmother, so they can follow later changes.
# Everything already saved counts as set by the player.
class AddAutomaticToRelationships < ActiveRecord::Migration[8.1]
  def change
    add_column :relationships, :automatic, :boolean, default: false, null: false
  end
end
