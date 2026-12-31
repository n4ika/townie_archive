module SimsHelper
  # "Barista, Retail Employee", for lists
  def jobs_in_words(sim)
    [ career_name(sim), sim.second_career&.name ].compact.join(", ")
  end

  # "Retail Employee", with small letters after it for anything that isn't part-time
  def second_job_fact(sim)
    job = sim.second_career
    safe_join([ job.name, (tag.small(job.kind) unless job.part_time?) ].compact, " ") if job
  end

  # "Young adult · She / her"
  def sim_summary(sim)
    [ sim.age.humanize, sim.pronouns ].compact.join(" · ")
  end

  # "Self-Employed" shows what the player typed in, if anything
  def career_name(sim)
    return "No career" unless sim.career

    sim.occupation || sim.career.name
  end

  # "Education", with small letters after it for "Florist, Self-Employed" or a part-time job. A link to add one if there's none.
  def career_fact(sim)
    return add_basics_link(sim, "Add a career") unless sim.career

    note = sim.occupation ? sim.career.name : sim.career.kind
    safe_join([ career_name(sim), (tag.small(note) unless note == "Full-time") ].compact, " ")
  end

  def aspiration_fact(sim)
    return add_basics_link(sim, "Add an aspiration") unless sim.aspiration

    safe_join([ sim.aspiration.name, " ", tag.small(sim.aspiration.category) ])
  end

  # The most committed romance from their relationships, such as { "Husband" => a link }, or Single. Children don't have one.
  def partner_fact(sim)
    return {} if sim.young?

    partner = sim.partner_relationship
    return { "Relationship status" => "Single" } unless partner

    { partner.label_for(sim) => link_to(partner.other_than(sim).name, partner.other_than(sim)) }
  end

  # The family's household has its own pop-up, so its row has its own link
  def household_fact(sim)
    label = sim.household ? "Change" : "Choose a household"
    change = link_to(label, edit_sim_section_path(sim, "household"), class: sim.household ? "fact-link" : "fact-add", data: { turbo_frame: "modal" },
                     aria: { label: "#{label.split.first} #{sim.first_name}'s household" })
    sim.household ? safe_join([ link_to(sim.household.name, sim.household), " ", change ]) : change
  end

  def age_options
    Sim.ages.keys.map { |age| [ age.humanize, age ] }
  end

  # The Sims filter. Statuses come from each Sim's relationships.
  def relationship_filter_options
    [ [ "Married or partnered (young adult and older)", "couple" ], [ "Married", "married" ], [ "Engaged", "engaged" ],
      [ "Partnered or promised", "partnered" ], [ "Single", "single" ] ]
  end

  def life_state_options(selected, filter: false)
    occults = Current.user.life_states_in(Sim::OCCULTS, keep: selected)
    occults = [ [ "Any occult", "occult" ], *occults ] if filter

    options_for_select([ "Sim" ], selected) +
      grouped_options_for_select({ "Occults" => occults, "Other" => Current.user.life_states_in(Sim::OTHER_LIFE_STATES, keep: selected) }, selected)
  end

  # Each option says which ages can take it, so the form can offer only what fits the Sim's age
  # The second job's menu has part-time jobs first, because they're the ones the game allows.
  def career_options(selected, first: nil)
    careers = Career.for_player(Current.user, keep: selected.to_i).jobs.order(:position).group_by(&:kind)
    groups = [ first, *Career::JOB_KINDS ].compact.uniq.filter_map { |kind| [ kind, careers[kind].map { |career| career_option(career) } ] if careers[kind] }

    grouped_options_for_select(groups, selected)
  end

  # After-school activities for children and teens, or university activities for students.
  # With no kind, it lists both, grouped, for the Sims list filter.
  def activity_options(selected, kind = nil)
    unless kind
      groups = { "After-school activity" => "After-school (children and teens)", "University activity" => "University" }
      activities = Career.for_player(Current.user, keep: selected.to_i).activities.order(:position).group_by(&:kind)
      return grouped_options_for_select(groups.filter_map { |name, label| [ label, activities[name].map { |activity| career_option(activity) } ] if activities[name] }, selected)
    end

    activities = Career.for_player(Current.user).where(kind: kind).order(:position)
    activities = Career.where(id: activities.ids).or(Career.where(id: selected)).order(:position) if selected

    options_for_select(activities.map { |activity| career_option(activity) }, selected)
  end

  # Without Discover University, only for a Sim who already has something there
  def show_university?(sim) = sim.grown_up? && (sim.studying? || Current.user.pack_on?(PackChoices::UNIVERSITY_PACK))

  # Someone with a degree can't be Not enrolled, so it isn't in their menu
  def university_status_options(sim = nil)
    statuses = Sim.university_statuses.keys
    statuses -= [ "not_enrolled" ] if sim&.persisted? && sim.earned_degrees.exists?
    statuses.map { |status| [ status.humanize, status ] }
  end
  def university_options = Sim::UNIVERSITIES.invert.to_a

  # Each degree says where it's distinguished, so the checkbox only shows when it applies
  def degree_options(selected)
    options_for_select(Degree.order(:position).map { |degree| [ degree.name, degree.id, { data: { distinguished_at: degree.distinguished_at.join(" ") } } ] }, selected)
  end

  def career_option(career)
    [ career.name, career.id, { data: { ages: career.ages.join(" ") } } ]
  end

  # "Pip is a child, but Barista is for teens and older."
  def misfit_sentence(sim, choice)
    "#{sim.first_name} is #{sim.age.humanize.downcase.then { |age| age.match?(/\A[aeiou]/) ? "an #{age}" : "a #{age}" }}, but #{choice.name} is for #{choice.ages_label}."
  end

  # Grouped by category, with the ones for children and teens on their own at the end
  def aspiration_options(selected)
    everyone, younger = Aspiration.for_player(Current.user, keep: selected).order(:name).partition { |aspiration| aspiration.age == "Teen and older" }
    groups = everyone.group_by(&:category).sort + younger.group_by(&:age).sort

    grouped_options_for_select(
      groups.map { |label, aspirations| [ label, aspirations.map { |aspiration| [ aspiration.name, aspiration.id ] } ] },
      selected
    )
  end

  CAS_GROUP_ORDER = %w[Emotional Hobby Lifestyle Social].freeze

  # Traits for the picker, by heading: { "Emotional" => [traits], ... }
  def trait_groups(scope, keep: nil)
    groups = scope.for_player(Current.user, keep: keep).order(:name).group_by(&:group)
    groups.sort_by { |name, _| [ CAS_GROUP_ORDER.index(name) || CAS_GROUP_ORDER.size, name ] }.to_h
  end

  private

  def add_basics_link(sim, text)
    link_to text, edit_sim_section_path(sim, "basics"), class: "fact-add", data: { turbo_frame: "modal" }
  end
end
