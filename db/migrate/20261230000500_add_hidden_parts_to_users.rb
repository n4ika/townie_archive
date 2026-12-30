class AddHiddenPartsToUsers < ActiveRecord::Migration[8.1]
  # The details and dashboard sections a player turned off. Everything shows until they do.
  def change
    add_column :users, :hidden_parts, :string, array: true, default: [], null: false
  end
end
