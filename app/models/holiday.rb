# A holiday in a save's calendar. It's on a day of a season, such as day 12 of fall, and comes back every year.
class Holiday < ApplicationRecord
  SEASONS = %w[spring summer fall winter].freeze
  WEEKDAYS = %w[Sunday Monday Tuesday Wednesday Thursday Friday Saturday].freeze # every season starts on a Sunday
  LONGEST_SEASON = 28

  # The game only has the first and last. School only takes a mod.
  DAYS_OFF = { "everyone" => "Work and school", "school" => "School only", "nobody" => "Nobody" }.freeze

  MAX_TRADITIONS = 5 # the game's limit
  TRADITIONS = [
    "Air Grievances", "Appreciate an Object", "Art & Music Spirit", "Attend Holiday Ceremony", "Baking", "Bar-B-Que", "Cleaning",
    "Countdown to Midnight", "Decorate", "Drinking", "Egg Hunt", "Exercise", "Fasting", "Father Winter", "Festive Lighting", "Festive Spirit",
    "Fighting", "Fire", "Fireworks", "Flower Bunny", "Games", "Gardening", "Give Flowers", "Give Gifts", "Go on a Date", "Go on a Vacation or Travel",
    "Grand Meal", "Holiday Gnomes", "Invite Guests", "Light Kinara", "Light Menorah", "Make Resolutions", "Mischief Spirit", "Open Presents",
    "Party Spirit", "Polar Bear Plunge", "Remembrance", "Romantic Spirit", "Spooky Spirit", "Sports TV", "Streaking", "Tell Stories",
    "Thankful Spirit", "Trick or Treat", "Watch Romantic TV", "Water Fun", "Wear Costumes"
  ].freeze

  belongs_to :game_save

  enum :season, SEASONS.index_by(&:itself), prefix: true, validate: true
  enum :day_off, DAYS_OFF.keys.index_by(&:itself), prefix: true, validate: true

  normalizes :name, with: ->(name) { name.squish }
  normalizes :traditions, with: ->(names) { names.compact_blank.uniq.sort }
  normalizes :own_traditions, :notes, with: ->(text) { text.strip.presence }

  validates :name, presence: true, length: { maximum: 100 }
  validates :traditions, length: { maximum: MAX_TRADITIONS, message: "can have up to #{MAX_TRADITIONS} from the game" }
  validate -> { errors.add(:traditions, "must come from the list") if (traditions - TRADITIONS).any? }
  validate -> { errors.add(:day, "must be from 1 to #{last_day}") unless day&.between?(1, last_day) }

  scope :in_order, -> { order(:day, :created_at, :id) }

  def weekday = WEEKDAYS[(day - 1) % 7]

  # One on each line. Dashes and bullets at the start are left out, because the list has its own.
  def own_traditions_list
    own_traditions.to_s.lines.map { |line| line.strip.sub(/\A[-*•]\s+/, "") }.compact_blank
  end

  # If a season gets shorter, this moves to the same weekday in its last week
  def fit_into(length)
    self.day = length - 6 + (day - 1) % 7 if length && day > length
  end

  private

  def last_day = game_save&.season_length || LONGEST_SEASON
end
