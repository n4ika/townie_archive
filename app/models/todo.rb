# Something a player wants to do in a save. What the website spots by itself, such as a club without
# a leader, isn't one of these. That's Dashboard#to_sort_out.
class Todo < ApplicationRecord
  KINDS = { "play" => "Play", "prep" => "Prep", "idea" => "Idea", "other" => "Other" }.freeze

  # In addresses and forms, what it's about is written like "sim-12" or "world-3". Blank is the whole save.
  ABOUT = { "household" => :household, "sim" => :sim, "world" => :world, "lot" => :save_lot }.freeze

  belongs_to :game_save
  belongs_to :household, optional: true
  belongs_to :sim, optional: true
  belongs_to :save_lot, optional: true
  belongs_to :world, optional: true

  enum :kind, KINDS.keys.index_by(&:itself), prefix: true, validate: true

  normalizes :body, with: ->(body) { body.squish }
  validates :body, presence: { message: "needs a few words" }, length: { maximum: 200 }
  before_validation :connect_about, if: :about_changed?
  validate -> { errors.add(:base, "Choose something in this save for it to be about") }, if: -> { @about_missing }

  scope :unfinished, -> { where(done_at: nil).order(:created_at, :id) }
  scope :finished, -> { where.not(done_at: nil).order(done_at: :desc, id: :desc) }
  scope :with_about, -> { includes(:household, :sim, :world, :save_lot) }

  # A household's list has its Sims' to-dos too, and a world's list has its lots'
  scope :for_page, ->(record) {
    case record
    when Household then where(household: record).or(where(sim_id: record.sims.select(:id)))
    when World then where(world: record).or(where(save_lot_id: SaveLot.joins(:lot).where(lots: { world_id: record.id }).select(:id)))
    when Sim then where(sim: record)
    when SaveLot then where(save_lot: record)
    end
  }

  def self.human_attribute_name(name, options = {}) = name.to_s == "body" ? "The to-do" : super

  def self.key_for(record)
    kind = { Household => "household", Sim => "sim", World => "world", SaveLot => "lot" }.fetch(record.class)
    "#{kind}-#{record.id}"
  end

  def about = household || sim || save_lot || world

  def about_key
    about_changed? ? @about_key : (about && self.class.key_for(about))
  end

  def about_key=(key)
    @about_key = key.to_s
  end

  def done = done_at.present?

  def done=(value)
    self.done_at = ActiveModel::Type::Boolean.new.cast(value) ? done_at || Time.current : nil
  end

  private

  def about_changed? = !@about_key.nil?

  # Turns "sim-12" into that Sim, if it's in this save
  def connect_about
    kind, id = @about_key.split("-", 2)
    record = find_about(kind, id)
    @about_missing = kind.present? && record.nil?
    return if @about_missing

    ABOUT.each { |name, association| public_send("#{association}=", (record if name == kind)) }
  end

  def find_about(kind, id)
    case kind
    when "household" then game_save.households.find_by(id: id)
    when "sim" then game_save.sims.find_by(id: id)
    when "lot" then game_save.save_lots.find_by(id: id)
    when "world" then World.find_by(id: id)
    end
  end
end
