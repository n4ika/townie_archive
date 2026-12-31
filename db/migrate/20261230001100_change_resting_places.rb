# "Home lot" became part of "Another lot", and cemeteries got their own choice
class ChangeRestingPlaces < ActiveRecord::Migration[8.1]
  def up
    execute "UPDATE deaths SET resting_place = 'other_lot' WHERE resting_place = 'home_lot'"
    execute <<~SQL
      UPDATE deaths SET resting_place = 'cemetery'
      FROM save_lots JOIN lot_types ON lot_types.id = save_lots.lot_type_id
      WHERE deaths.save_lot_id = save_lots.id AND lot_types.name = 'Cemetery' AND deaths.resting_place = 'other_lot'
    SQL
  end

  def down
    execute "UPDATE deaths SET resting_place = 'other_lot' WHERE resting_place = 'cemetery'"
  end
end
