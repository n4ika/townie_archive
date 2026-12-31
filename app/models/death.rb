# How a Sim or pet died. At rest, they're in the graveyard and out of their household.
# A playable ghost stays in the household and counts as one of the living.
class Death < ApplicationRecord
  RESTING_PLACES = { "cemetery" => "Cemetery", "other_lot" => "Another lot", "gone" => "Destroyed" }.freeze
  OTHER = "other" # in the Cause of death menu
  PREFIX = "Death by "
  SHAPES = %w[shoulder heart gothic arch].freeze
  STONES = %w[gray rose sand slate].freeze

  belongs_to :sim, optional: true
  belongs_to :pet, optional: true
  belongs_to :save_lot, optional: true     # where they're laid to rest
  belongs_to :household, optional: true    # the last one they lived in
  belongs_to :relationship, optional: true # the marriage this death ended

  enum :resting_place, RESTING_PLACES.keys.index_by(&:itself), prefix: :rests, validate: { allow_nil: true }

  # From the pop-up: the cause as a trait's ID or "other", the cemetery, which has its own menu, and what else changes
  attr_writer :cause_choice, :own_cause, :cemetery_id
  %i[widow leave_clubs].each do |choice|
    define_method("#{choice}=") { |value| instance_variable_set("@#{choice}", ActiveModel::Type::Boolean.new.cast(value)) }
    define_method(choice) { instance_variable_get("@#{choice}") != false }
  end

  normalizes :cause, :happened, with: ->(text) { text.squish.presence }
  normalizes :note, with: ->(text) { text.strip.presence }

  before_validation :find_cause
  before_validation :find_resting_lot

  validates :cause, presence: { message: "of death can't be blank" }, length: { maximum: 100 }
  validates :happened, length: { maximum: 100 }
  validate -> { errors.add(:base, "Choose which cemetery they're laid to rest in") if rests_cemetery? && save_lot.nil? }
  validate -> { errors.add(:base, "Choose which lot they're laid to rest on") if rests_other_lot? && save_lot.nil? }
  validate -> { errors.add(:base, "That lot isn't in this save") if save_lot && game_save && save_lot.game_save_id != game_save.id }

  scope :at_rest, -> { where(ghost: false) }
  scope :in_save, ->(game_save) {
    where(sim_id: Sim.where(game_save: game_save).select(:id))
      .or(where(pet_id: Pet.where(household: Household.where(game_save: game_save)).select(:id)))
  }

  # A new one, remembering how things are now
  def self.for(record, details = {})
    new(record.is_a?(Pet) ? { pet: record } : { sim: record, former_life_state: record.life_state }) do |death|
      death.household = record.household
      death.assign_attributes(details)
    end
  end

  def self.causes = Trait.where(category: "Death").order(:name)

  def record = sim || pet
  def game_save = sim ? sim.game_save : pet&.household&.game_save

  def cause_choice
    return @cause_choice if @cause_choice

    cause_trait&.id&.to_s || (OTHER if cause.present?)
  end

  def cemetery_id = @cemetery_id || (save_lot_id if rests_cemetery?)
  def at_home? = save_lot_id.present? && save_lot_id == household&.save_lot_id
  def own_cause = @own_cause || (cause unless cause_trait)

  # "Old age" for the trait Death by Old Age. What players type stays as they wrote it.
  def cause_in_words = Death.in_words(cause)

  def self.in_words(cause)
    return cause unless cause.start_with?(PREFIX, "Consumed by")

    cause.delete_prefix(PREFIX).downcase.sub("murphy", "Murphy").sub("the mother", "the Mother").upcase_first
  end

  # The headstone keeps its shape and color, unless it's destroyed
  def shape = rests_gone? ? "broken" : (pet_id ? "pet" : SHAPES[id % SHAPES.size])
  def stone = STONES[(id + id / SHAPES.size) % STONES.size]

  # Who they were married to, for the checkbox
  def marriage
    return unless sim

    @marriage ||= Relationship.involving(sim).joins(:relationship_type).find_by(relationship_types: { name: "Spouse" })
  end

  # Who the marriage this death ended was with
  def spouse_id = relationship && ([ relationship.sim_id, relationship.other_sim_id ] - [ sim_id ]).first

  # Saves it, and changes what follows from it. True if it worked.
  def record!
    adding = new_record?

    transaction do
      next false unless save

      if sim
        swap_trait if adding || saved_change_to_cause?
        move if adding || saved_change_to_ghost?
        end_marriage if adding && widow
        leave_all_clubs if adding && leave_clubs && !ghost?
      end
      true
    end
  end

  # Brings them back, with their household, life state and marriage as they were
  def undo!
    transaction do
      if sim
        SimTrait.where(sim: sim, trait: Death.causes.where(name: cause)).delete_all
        sim.update_columns(household_id: sim.household_id || household_id, life_state: living_state)
        Relationship.where(id: relationship_id, relationship_type: RelationshipType.where(name: "Late spouse"))
                    .update_all(relationship_type_id: RelationshipType.find_by!(name: "Spouse").id)
      end
      destroy!
    end
  end

  private

  def cause_trait
    return unless cause

    @cause_trait = Death.causes.find_by(name: cause) if @cause_trait&.name != cause
    @cause_trait
  end

  def find_cause
    return unless @cause_choice

    self.cause = @cause_choice == OTHER ? @own_cause : Death.causes.find_by(id: @cause_choice)&.name
  end

  def find_resting_lot
    self.save_lot_id = @cemetery_id if rests_cemetery? && @cemetery_id
    self.save_lot = nil if resting_place.nil? || rests_gone?
  end

  def swap_trait
    SimTrait.where(sim: sim, trait: Death.causes.where(name: cause_before_last_save)).delete_all if cause_before_last_save
    SimTrait.find_or_create_by!(sim: sim, trait: cause_trait) if cause_trait
  end

  # Straight to the database, so an older Sim who breaks a newer rule can still be laid to rest
  def move
    if ghost?
      sim.update_columns(life_state: "Ghost", household_id: sim.household_id || household_id)
    else
      sim.update_columns(life_state: living_state, household_id: nil)
    end
  end

  # What they were before becoming a ghost
  def living_state = sim.life_state == "Ghost" ? former_life_state || "Sim" : sim.life_state

  def end_marriage
    return unless marriage

    marriage.update_columns(relationship_type_id: RelationshipType.find_by!(name: "Late spouse").id)
    update_columns(relationship_id: marriage.id)
  end

  def leave_all_clubs
    Club.where(leader_id: sim_id).update_all(leader_id: nil)
    ClubMembership.where(sim_id: sim_id).delete_all
  end
end
