class GameSave < ApplicationRecord
  include SaveSettings

  DEFAULT_NAME = "New save"

  has_many :photos, dependent: :destroy # first, so the files go too
  has_many :todos, dependent: :delete_all
  has_many :holidays, dependent: :delete_all
  has_many :small_businesses, dependent: :delete_all
  has_many :households, dependent: :destroy
  has_many :sims, dependent: :destroy
  has_many :save_lots, dependent: :delete_all
  has_many :clubs, dependent: :destroy
  has_many :dynasties, dependent: :destroy
  after_create :add_missing_lots
  after_update :fit_holidays, if: -> { saved_change_to_season_length? && season_length }

  belongs_to :user
  belongs_to :default_rental_owner, class_name: "Household", optional: true
  validate :rental_owner_is_in_this_save, if: :default_rental_owner_id

  enum :starting_season,
       { spring: "spring", summer: "summer", fall: "fall", winter: "winter" },
       validate: { allow_nil: true }

  normalizes :name, with: ->(name) { name.squish }
  validates :name, presence: true, length: { maximum: 100 }

  # Without the lots in worlds the player has turned off
  def shown_lots
    user.all_worlds? ? save_lots : save_lots.where(lot_id: Lot.where(world_id: user.shown_worlds(self).select(:id)).select(:id))
  end

  def lots_in(world)
    save_lots.includes(:lot_type, lot: :neighbourhood)
             .where(lots: { world_id: world.id })
             .order(:name)
  end

  # Copies in any lots this save doesn't have yet.
  def add_missing_lots
    rows = Lot.where.not(id: save_lots.select(:lot_id))
              .pluck(:id, :name, :lot_type_id)
              .map do |lot_id, name, lot_type_id|
      { game_save_id: id, lot_id: lot_id, name: name, lot_type_id: lot_type_id }
    end

    SaveLot.insert_all(rows) if rows.any?
  end

  private

  # Shorter seasons have no room for holidays late in a long one
  def fit_holidays
    holidays.where(day: (season_length + 1)..).find_each do |holiday|
      holiday.fit_into(season_length)
      holiday.save!
    end
  end

  def rental_owner_is_in_this_save
    errors.add(:base, "That owner isn't in this save") unless default_rental_owner&.game_save_id == id
  end
end
