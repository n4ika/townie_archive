# A second job, and every degree a Sim has earned. Until now, a graduated Sim's only degree was on the Sim.
# From here on, the Sim's own school and degree are what they're studying now.
class AddSecondJobsAndEarnedDegrees < ActiveRecord::Migration[8.1]
  def up
    add_reference :sims, :second_career, foreign_key: { to_table: :careers }

    create_table :earned_degrees do |t|
      t.references :sim, null: false, foreign_key: { on_delete: :cascade }
      t.references :degree, foreign_key: true
      t.string :university
      t.boolean :distinguished, null: false, default: false
      t.boolean :honors, null: false, default: false
      t.timestamps
    end

    graduated = "university_status = 'graduated' AND (degree_id IS NOT NULL OR university IS NOT NULL)"
    execute <<~SQL
      INSERT INTO earned_degrees (sim_id, degree_id, university, distinguished, honors, created_at, updated_at)
      SELECT id, degree_id, university, distinguished, honors, NOW(), NOW() FROM sims WHERE #{graduated} ORDER BY id
    SQL
    execute "UPDATE sims SET degree_id = NULL, university = NULL, distinguished = FALSE, honors = FALSE WHERE #{graduated}"
  end

  # Each graduated Sim gets their first degree back
  def down
    execute <<~SQL
      UPDATE sims SET degree_id = first.degree_id, university = first.university, distinguished = first.distinguished, honors = first.honors
      FROM (SELECT DISTINCT ON (sim_id) * FROM earned_degrees ORDER BY sim_id, id) AS first
      WHERE first.sim_id = sims.id AND sims.university_status = 'graduated'
    SQL
    drop_table :earned_degrees
    remove_reference :sims, :second_career, foreign_key: { to_table: :careers }
  end
end
