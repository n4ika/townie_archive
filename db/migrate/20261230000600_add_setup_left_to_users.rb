class AddSetupLeftToUsers < ActiveRecord::Migration[8.1]
  # The "Make it yours" steps a new account still has to do. Accounts from before this have none.
  def change
    add_column :users, :setup_left, :string, array: true, default: [], null: false
  end
end
