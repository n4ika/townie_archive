# Traits and skills from the Sims tab, and the Relationships tab from an export.
# Traits are written like "Bookworm; Good", and skills like "Logic 7; Gardening 4".
# A Relationships row reads "Sim is Other Sim's Relationship", such as "Cosima Hartwell · Child · Odessa Hartwell".
module ImportPlan::Details
  SKILL_ENTRY = /\A(.+?)[\s:]+(?:level\s*)?(\d+)\z/i

  private

  def details_additions = { "relationship" => @relationships.size, "degree" => @earned_degrees.size }

  # Called for each new Sim, once it's in the plan
  def plan_details(row, member)
    traits = traits_from(row, member.record)
    skills = skills_from(row)
    @sim_details << [ member, traits, skills ] if traits.any? || skills.any?
  end

  # A name can belong to two kinds (Clingy is a toddler trait and a childhood phase), so the one for the Sim's age wins.
  # Personality/CAS traits that can't be combined keep the first one, as dynasty ideals do. Too many only gets a reminder later.
  def traits_from(row, sim)
    entries(row["traits"]).each_with_object([]) do |name, chosen|
      options = traits_by_name[Import.simplify(name)]
      next missing(row, "Trait", name, "It will be left out.") unless options

      trait = options.find { |option| option.fits?(sim.age) } || options.first
      next if chosen.include?(trait)

      clash = Trait.clashes(chosen + [ trait ]).first
      next chosen << trait unless clash

      add_problem "clash.#{row.key}.#{trait.id}", row.title, "#{Trait.clash_sentence([ clash ]).delete_suffix(".")}. #{trait.name} will be left out."
    end
  end

  # { skill => level }. A level past the skill's top becomes the top.
  def skills_from(row)
    entries(row["skills"]).each_with_object({}) do |text, levels|
      name, level = text.match(SKILL_ENTRY)&.captures
      skill = name && skills_by_name[Import.simplify(name)]
      next missing(row, "Skill", text, "It will be left out. Skills are written with their level, like “Logic 7”.") unless skill && level.to_i.positive?

      level = level.to_i
      if level > skill.max_level
        add_problem "level.#{row.key}.#{skill.id}", row.title, "#{skill.name} only goes to level #{skill.max_level}, so it will be #{skill.max_level}."
        level = skill.max_level
      end
      levels[skill] = level
    end
  end

  def plan_relationships
    @relationships = []
    @import.backup_rows("Relationships").each { |row| plan_relationship(row) }
  end

  def plan_relationship(row)
    name, label, other_name = needed(row, "Sim", "a Sim"), needed(row, "Relationship", "a relationship"), needed(row, "Other Sim", "the other Sim")
    return unless name && label && other_name

    sim = sim_called(name) || missing(row, "Sim", name, "Their relationship will be skipped.")
    other = sim_called(other_name) || missing(row, "Sim", other_name, "Their relationship will be skipped.")
    type = relationship_types[Import.simplify(label)] || missing(row, "Relationship", label, "It will be skipped.")
    return unless sim && other && type && !sim.equal?(other)
    return if [ sim, other ].none?(ImportPlan::Member) && (existing_ties.include?([ [ sim.id, other.id ].sort, type.kind ]) || "#{name} #{other_name}".match?(/ #\d/))
    return if @relationships.any? { |one, two, kept| kept.kind == type.kind && [ one, two ].all? { |each| each.equal?(sim) || each.equal?(other) } }

    # "Sim is Other Sim's type" is saved from Other Sim's side
    unless type.allowed_between?(record_of(other), record_of(sim))
      return add_problem("romance.#{row.key}", row.title, "Romance isn't available for children, or between a teen and an adult. It will be skipped.")
    end

    @relationships << [ other, sim, type, row["Automatic"] == "Yes" ]
  end

  # Only for Sims this import adds. The ones already in the save keep the degrees they have.
  def plan_degrees
    @import.backup_rows("Degrees").each do |row|
      next unless row["Sim"]

      member = sim_called(row["Sim"]) || missing(row, "Sim", row["Sim"], "Their degree will be skipped.")
      school = choice(row, "School", "School", universities)
      degree = choice(row, "Degree", "Degree", degrees)
      next unless member.is_a?(ImportPlan::Member) && (school || degree)

      member.record.university_status = "graduated" if member.record.university_not_enrolled? && member.record.grown_up?
      @earned_degrees << [ member, { university: school, degree_id: degree&.id, honors: yes?(row, "Honors", "Honors"),
                                     distinguished: yes?(row, "Distinguished", "Distinguished") && degree&.distinguished_at?(school) || false } ]
    end
  end

  # Two Sims who were here before keep the relationships they have, and can get new kinds.
  # A name with a number is one of several from an export, so we can't tell who it is here.
  def existing_ties
    @existing_ties ||= Relationship.where(sim_id: Sim.where(game_save: @save).select(:id)).joins(:relationship_type)
                                   .pluck(:sim_id, :other_sim_id, "relationship_types.kind").to_set { |sim_id, other_id, kind| [ [ sim_id, other_id ].sort, kind ] }
  end

  def record_of(sim) = sim.is_a?(ImportPlan::Member) ? sim.record : sim

  # "Bookworm; Good" or "Bookworm, Good"
  def entries(text) = text.to_s.split(/[;,]/).map(&:strip).compact_blank.uniq

  def traits_by_name = @traits_by_name ||= Trait.order(:id).group_by { |trait| Import.simplify(trait.name) }
  def skills_by_name = @skills_by_name ||= Skill.all.index_by { |skill| Import.simplify(skill.name) }

  # By name, or the gendered labels such as Mother or Husband. Names win if they ever overlap.
  def relationship_types
    @relationship_types ||= begin
      types = RelationshipType.ordered.to_a
      gendered = types.flat_map { |type| [ [ Import.simplify(type.feminine), type ], [ Import.simplify(type.masculine), type ] ] }
      gendered.reverse.to_h.merge(types.to_h { |type| [ Import.simplify(type.name), type ] })
    end
  end

  # After the Sims are in, so new ones have an ID
  def save_sim_details
    traits = @sim_details.flat_map { |member, chosen, _| chosen.map { |trait| { sim_id: member.id, trait_id: trait.id } } }
    skills = @sim_details.flat_map { |member, _, levels| levels.map { |skill, level| { sim_id: member.id, skill_id: skill.id, level: level } } }
    ties = @relationships.map { |sim, other, type, automatic| { sim_id: sim.id, other_sim_id: other.id, relationship_type_id: type.id, automatic: automatic } }

    SimTrait.insert_all!(traits) if traits.any?
    SimSkill.insert_all!(skills) if skills.any?
    Relationship.insert_all!(ties) if ties.any?

    degrees = @earned_degrees.map { |member, earned| earned.merge(sim_id: member.id) }
    EarnedDegree.insert_all!(degrees) if degrees.any?
  end
end
