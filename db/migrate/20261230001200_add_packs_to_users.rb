class AddPacksToUsers < ActiveRecord::Migration[8.1]
  # Only what's turned off is kept, so anything new is on for everyone
  def change
    add_column :users, :packs_off, :string, array: true, null: false, default: []
    add_column :users, :hidden_world_ids, :bigint, array: true, null: false, default: []
  end
end
