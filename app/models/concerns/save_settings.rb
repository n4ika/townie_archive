# How a player plays a save: the game's options they use, and their house rules.
# The dashboard shows what's filled in, and nothing here changes how the website works.
module SaveSettings
  extend ActiveSupport::Concern

  # Each setting's label, and what its menu offers
  SETTINGS = {
    lifespan: [ "Lifespan", { "short" => "Short", "normal" => "Normal", "long" => "Long" } ],
    season_length: [ "Season length", { 7 => "7 days", 14 => "14 days", 28 => "28 days" } ],
    played_aging: [ "Played Sims age", { "yes" => "Yes", "active" => "Only the active household", "no" => "No" } ],
    unplayed_aging: [ "Unplayed Sims age", { "yes" => "Yes", "no" => "No" } ],
    neighborhood_stories: [ "Neighborhood stories", { "all" => "All households", "unplayed" => "Only unplayed households",
                                                      "played" => "Only played households", "off" => "Off" } ]
  }.freeze

  included do
    # House rules took the place of the save's notes, so what players already wrote there is kept
    alias_attribute :house_rules, :notes

    normalizes :lifespan, :played_aging, :unplayed_aging, :neighborhood_stories, with: ->(choice) { choice.presence }
    SETTINGS.each { |setting, (_, choices)| validates setting, inclusion: { in: choices.keys }, allow_nil: true }
  end

  # { "Lifespan" => "Long" }, with only the settings that are filled in
  def settings_in_words
    SETTINGS.to_h { |setting, (label, choices)| [ label, choices[self[setting]] ] }.compact
  end

  # One rule on each line. Dashes and bullets at the start are left out, because the list has its own.
  def house_rules_list
    house_rules.to_s.lines.map { |line| line.strip.sub(/\A[-*•]\s+/, "") }.compact_blank
  end

  def settings? = settings_in_words.any? || house_rules.present?
end
