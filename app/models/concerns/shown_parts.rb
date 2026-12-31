# What one player sees: the details they track and their dashboard sections.
# Hiding something never deletes it, and exports still include it.
module ShownParts
  extend ActiveSupport::Concern

  DETAILS = {
    "todo-menu" => [ "To-do in the menu", "Also the to-do cards on household, Sim, world and lot pages" ],
    "calendar" => [ "Calendar in the menu", "Seasons and holidays" ],
    "deaths" => [ "Deaths and the graveyard", "Record a death on Sims and pets, and see their headstones" ],
    "household-status" => [ "Household status", "Playing, Paused or Finished" ],
    "rental-details" => [ "Rental details", "Rent, lease length, rating and rules on each unit" ],
    "dynasty-levels" => [ "Dynasty prestige and unity", "The levels from 1 to 10" ],
    "ducks" => [ "Ducks", "One might turn up" ]
  }.freeze

  # These are also the sections' ids on the dashboard
  DASHBOARD = {
    "to-do" => "To-do", "totals" => "Totals", "save-settings" => "Save settings", "population" => "Population", "households" => "Households",
    "dynasties-clubs" => "Dynasties & clubs", "sims" => "Sims", "worlds-lots" => "Worlds & lots"
  }.freeze

  ALL = [ *DETAILS.keys, *DASHBOARD.keys ].freeze

  def shows?(part) = hidden_parts.exclude?(part)

  # Only what's hidden is kept, so anything new shows for everyone
  def shown_parts=(parts)
    self.hidden_parts = ALL - Array(parts)
  end

  def hide_part(part)
    update!(hidden_parts: hidden_parts | [ part ]) if ALL.include?(part)
  end

  # The one for dynasties and clubs goes by the player's packs too
  def shown_dashboard_sections
    sections = DASHBOARD.select { |id, _| shows?(id) }
    return sections unless sections.key?("dynasties-clubs")
    return sections.except("dynasties-clubs") unless clubs? || dynasties?

    sections.merge("dynasties-clubs" => [ ("Dynasties" if dynasties?), ("clubs" if clubs?) ].compact.join(" & ").upcase_first)
  end
end
