# The trait was called "Moderate Cretive Affinity". Sims who have it keep it.
class FixCreativeAffinityTrait < ActiveRecord::Migration[8.1]
  def up = rename("Moderate Cretive Affinity", "Moderate Creative Affinity")
  def down = rename("Moderate Creative Affinity", "Moderate Cretive Affinity")

  private

  def rename(old_name, new_name)
    execute "UPDATE traits SET name = #{connection.quote(new_name)} WHERE name = #{connection.quote(old_name)}"
  end
end
