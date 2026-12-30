module RelationshipsHelper
  # "her", "his" or "their", from a Sim's pronouns
  def possessive(sim)
    case sim.pronouns.to_s.downcase
    when /\Ashe\b/ then "her"
    when /\Ahe\b/ then "his"
    else "their"
    end
  end

  # The line under the label menu: how this Sim will show on the other Sim's page
  def relationship_hint(viewer, other, type)
    "#{viewer.first_name} shows on #{other.first_name}'s page as #{possessive(other)} #{type.reverse.label_for(viewer).downcase}."
  end

  # "Barbara Moreno is Julia's grandmother"
  def family_line(changes, change)
    sim, other = changes.sims.values_at(change.link.sim_id, change.link.other_id)
    "#{other.name} is #{sim.first_name}'s #{changes.types.fetch(change.link.type).label_for(other).downcase}"
  end

  # "Through Alice", and what a changed one was before
  def family_note(changes, change)
    through = changes.sims[change.link.through]
    was = "Was #{change.relationship.relationship_type.name.downcase}" if change.change?
    [ ("Through #{through.first_name}" if through), was ].compact.join(". ").presence
  end

  # Labels for the menu, with the hint for each. Labels outside the game's ages are still offered, for mods,
  # except romance with children or between a teen and an adult.
  def relationship_label_options(viewer, other, types, selected = nil)
    options = types.select { |type| type.allowed_between?(viewer, other) }.map do |type|
      [ type.label_for(other), type.id, { data: { hint: relationship_hint(viewer, other, type) } } ]
    end
    options_for_select(options, selected)
  end
end
