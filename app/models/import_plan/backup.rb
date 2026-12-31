# Puts the rest of an export back: lots, units, small businesses, clubs, dynasties, and mods and CC.
# Everything is connected by name, the way SaveExport writes it.
module ImportPlan::Backup
  # A new club or dynasty. Members are Sims for a club, and [ Sim, role ] pairs for a dynasty.
  Group = Struct.new(:record, :members, :leader, :hangout_lot, :hangout_type) do
    def id = record.id
  end
  Business = Struct.new(:record, :owner, :save_lot)
  LibraryEntry = Struct.new(:record, :required, :used_by)

  private

  def backup_additions
    { "changed lot" => (@lots | @lot_owners.map(&:first)).size, "unit" => @units.size, "small business" => @businesses.size,
      "club" => @clubs.size, "dynasty" => @dynasties.size, "mod or CC entry" => @library.size, "to-do" => @todos.size, "holiday" => @holidays.size,
      "death" => @deaths.size }
  end

  # Lots and units come before households, because a home has to be the right type to move into
  def plan_places
    @lots, @lot_owners, @units = [], [], []
    @import.backup_rows("Lots").each { |row| plan_lot(row) }
    @import.backup_rows("Units").each { |row| plan_unit(row) }
  end

  # The rest needs households and Sims to connect to
  def plan_backup
    @lot_owners.select! { |owner| owner[1] = owner_called(*owner) }
    @businesses, @clubs, @dynasties, @ties, @library, @todos, @holidays, @deaths = [], [], [], [], [], [], [], []
    @import.backup_rows("Small businesses").each { |row| plan_business(row) }
    @import.backup_rows("Clubs").each { |row| plan_club(row) }
    @import.backup_rows("Club members").each { |row| plan_club_member(row) }
    @import.backup_rows("Dynasties").each { |row| plan_dynasty(row) }
    @import.backup_rows("Dynasty members").each { |row| plan_dynasty_member(row) }
    @import.backup_rows("Dynasty relationships").each { |row| plan_tie(row) }
    @import.backup_rows("Mods & CC").each { |row| plan_library_entry(row) }
    @import.backup_rows("To-do").each { |row| plan_todo(row) }
    @import.backup_rows("Holidays").each { |row| plan_holiday(row) }
    @import.backup_rows("Graveyard").each { |row| plan_death(row) }
  end

  # --- Lots and units ---

  # Every save already has every lot, so this only changes the ones the player changed in the export.
  # Lots that were also changed in this save are left alone, unless the player says otherwise.
  def plan_lot(row)
    save_lot = lot_in(row, "World", "Lot", "It will be skipped.")
    return unless save_lot&.editable?

    original = lot_details(save_lot.lot).merge(build_status: "not_started", value: nil, creator: nil, notes: nil)
    current = lot_details(save_lot).merge(build_status: save_lot.build_status, value: save_lot.value, creator: save_lot.creator, notes: plain(save_lot.notes))
    imported = imported_lot(row, save_lot)
    return if imported == original && row["Owner"].nil?

    replace = add_repeats?("lots")
    if imported != current
      return @repeated["lots"] << save_lot.name if (current != original || save_lot.owner_id) && !replace
      return unless change_lot(row, save_lot, imported)
    end

    @lot_owners << [ save_lot, row["Owner"], row ] if row["Owner"] && save_lot.lot_type&.ownable? && (save_lot.owner_id.nil? || replace)
  end

  def lot_details(lot) = { name: lot.name, lot_type_id: lot.lot_type_id }
  def plain(text) = text.to_s.gsub("\r\n", "\n").strip.presence

  def imported_lot(row, save_lot)
    lot_type = row["Lot type"] && (choice(row, "Lot type", "Lot type", lot_types, otherwise: "It will stay the same.") || save_lot.lot_type)
    # Apartments stay apartments and other lots can't become one, so an old backup's name, value and notes still come in
    lot_type = save_lot.lot.lot_type if save_lot.fixed_type? || lot_type&.apartment?

    { name: row["Your name for it"] || save_lot.lot.name, lot_type_id: lot_type&.id,
      build_status: choice(row, "Build status", "Build status", labels(SaveLot.build_statuses.keys), otherwise: "It will be Not started.") || "not_started",
      value: number(row, "Value", 0..SaveLot::MAX_VALUE, "Value"), creator: row["Creator"]&.squish.presence, notes: plain(row["Notes"]) }
  end

  def change_lot(row, save_lot, details)
    save_lot.assign_attributes(details)
    return @lots << save_lot if save_lot.valid?

    reasons = save_lot.errors.full_messages.to_sentence
    save_lot.restore_attributes
    add_problem "invalid.#{row.key}", save_lot.name, "#{reasons.delete_suffix(".")}. The lot will stay as it is."
    nil
  end

  def owner_called(save_lot, name, row)
    look_up(name, homes_by_name, existing_households) || missing(row, "Owner", name, "#{save_lot.name} will have no owner.")
  end

  def plan_unit(row)
    save_lot = lot_in(row, "World", "Lot", "Its units will be skipped.")
    return unless save_lot && row["Unit"]

    unless save_lot.lot_type&.rental?
      return add_problem("units.#{save_lot.id}", "Units", "#{save_lot.name} isn't a residential rental in this save. Its units will be skipped.", row: row)
    end

    units = save_lot.units.map(&:name) + @units.filter_map { |lot, name| name if lot == save_lot }
    @units << [ save_lot, row["Unit"], unit_details(row) ] if units.none? { |name| key_for(name) == key_for(row["Unit"]) }
  end

  def unit_details(row)
    { value: number(row, "Value", 0..Unit::MAX_VALUE, "Unit value"),
      rent_per_day: number(row, "Rent per day", 0..Unit::MAX_RENT, "Rent per day"),
      lease_days: number(row, "Lease length (days)", Unit::LEASE_DAYS, "Lease length"),
      rating: number(row, "Rating", Unit::RATINGS, "Unit rating"), rules: known(row, "Rules", "Unit rule", Unit::RULES) }
  end

  def lot_in(row, world, lot, outcome)
    return unless row[lot]

    find_lot(row[lot], row[world]) || missing(row, "Lot", [ row[lot], row[world] ].compact.join(", "), outcome)
  end

  def lot_types = @lot_types ||= LotType.order(:name).index_by { |type| Import.simplify(type.name) }

  # --- Small businesses ---

  def plan_business(row)
    name = row["Business name"]
    return unless name
    return @repeated["businesses"] << name if existing_businesses.include?(key_for(name)) && !add_repeats?("businesses")

    owner = row["Owner"] && sim_called(row["Owner"])
    return missing(row, "Business owner", row["Owner"] || "Nobody", "Their business will be skipped.") unless owner

    separate = row["Runs from"] == "Separate lot"
    record = SmallBusiness.new(name: name, kind: row["Type"], location: separate ? "separate" : "home")
    return unless valid?(row, record, except: %i[game_save owner])

    @businesses << Business.new(record, owner, (venue_for(row, name) if separate))
  end

  def venue_for(row, name)
    save_lot = lot_in(row, "World", "Lot", "The business will be added without a lot.")
    return unless save_lot
    return save_lot if save_lot.lot_type&.venue? && taken_venues.add?(save_lot.id)

    add_problem "venue.#{row.key}", name, "#{save_lot.name} isn't a free small business venue in this save. The business will be added without a lot."
    nil
  end

  def existing_businesses = @existing_businesses ||= SmallBusiness.where(game_save: @save).pluck(:name).map { |name| key_for(name) }.to_set
  def taken_venues = @taken_venues ||= SmallBusiness.where(game_save: @save).where.not(save_lot_id: nil).pluck(:save_lot_id).to_set

  # --- Clubs ---

  JOINING = { "opentojoin" => "open", "open" => "open", "inviteonly" => "invite", "invite" => "invite" }.freeze

  def plan_club(row)
    name = row["Club name"]
    return unless name
    return @repeated["clubs"] << name if existing_clubs.include?(key_for(name)) && !add_repeats?("clubs")

    joining = choice(row, "Joining", "Joining", JOINING, otherwise: "It will be Open.") || "open"
    record = Club.new(name: name, description: row["Description"], joining: joining)
    return unless valid?(row, record, except: :game_save)

    add_requirements(row, record)
    items(row["Activities"]).each do |activity|
      found = activities[Import.simplify(activity)]
      found ? record.club_activities.build(activity: found) : missing(row, "Activity", activity, "It will be left out.")
    end

    club = Group.new(record, identity_set)
    club.leader = row["Leader"] && (sim_called(row["Leader"]) || missing(row, "Club leader", row["Leader"], "#{name} will have no leader."))
    club.members << club.leader if club.leader
    club.hangout_lot = lot_in(row, "Hangout world", "Hangout lot", "#{name} will have no hangout.")
    club.hangout_type = row["Hangout lot type"] && choice(row, "Hangout lot type", "Hangout lot type", lot_types)
    remember(@clubs, clubs_by_name, club, row)
  end

  # Written like "Age: Teen" or "Skill: Gardening level 2"
  def add_requirements(row, club)
    items(row["Requirements"]).each do |text|
      label, value = text.split(": ", 2)
      kind = ClubRequirement::KINDS.key(label)
      value, level = value.to_s.split(/ level (?=\d+\z)/) if kind == "skill"
      fits = kind && ClubRequirement.values_for(kind).include?(value) && (kind != "skill" || ClubRequirement::SKILL_LEVELS.cover?(level.to_i))

      fits ? club.requirements.build(kind: kind, value: value, level: level) : missing(row, "Club requirement", text, "It will be left out.")
    end
  end

  def plan_club_member(row)
    return unless row["Club"] && row["Sim"]

    club = look_up(row["Club"], clubs_by_name, {})
    return if club.nil? # it's already in the save, so it stays as it is

    sim = sim_called(row["Sim"])
    sim ? club.members << sim : missing(row, "Club member", row["Sim"], "They won't be added to #{club.record.name}.")
  end

  def activities = @activities ||= Activity.all.index_by { |activity| Import.simplify(activity.name) }
  def clubs_by_name = @clubs_by_name ||= {}
  def existing_clubs = @existing_clubs ||= Club.where(game_save: @save).pluck(:name).map { |name| key_for(name) }.to_set

  # --- Dynasties ---

  def plan_dynasty(row)
    name = row["Dynasty name"]
    return unless name
    return @repeated["dynasties"] << name if existing_dynasties.key?(key_for(name)) && !add_repeats?("dynasties")

    levels = Dynasty::LEVELS
    record = Dynasty.new(
      name: name, generation: number(row, "Generation", 1..Dynasty::MAX_GENERATION, "Dynasty generation", otherwise: "It will be 1.") || 1,
      prestige: number(row, "Prestige", levels, "Prestige", otherwise: "It will be 1.") || 1,
      unity: number(row, "Unity", levels, "Unity", otherwise: "It will be 1.") || 1,
      ideals: ideals_from(row), skills: known(row, "Skills", "Skill", skill_names).first(Dynasty::MAX_CHOICES)
    )
    remember(@dynasties, dynasties_by_name, Group.new(record, []), row) if valid?(row, record, except: :game_save)
  end

  # If two can't be combined, the first one stays
  def ideals_from(row)
    known(row, "Ideals", "Ideal", Dynasty::IDEALS).each_with_object([]) do |ideal, kept|
      clash = (Dynasty.clashes_with(ideal) & kept).first
      next kept << ideal unless clash

      add_problem "clash.#{row.key}.#{ideal}", row["Dynasty name"], "#{ideal} can't be combined with #{clash}. It will be left out."
    end.first(Dynasty::MAX_CHOICES)
  end

  def known(row, field, label, names, among: items(row[field]))
    found, unknown = among.partition { |name| names.include?(name) }
    unknown.each { |name| missing(row, label, name, "It will be left out.") }
    found
  end

  def plan_dynasty_member(row)
    return unless row["Dynasty"] && row["Sim"]

    dynasty = look_up(row["Dynasty"], dynasties_by_name, {})
    return if dynasty.nil? # it's already in the save, so it stays as it is

    sim = sim_called(row["Sim"])
    return missing(row, "Dynasty member", row["Sim"], "They won't be added to #{dynasty.record.name}.") unless sim
    unless in_a_dynasty.add?(sim)
      return add_problem("dynasty.#{row.key}", row["Sim"], "They're already in a dynasty, so they won't be added to #{dynasty.record.name}.")
    end

    role = choice(row, "Role", "Role", labels(DynastyMembership.roles.keys), otherwise: "They'll be a member.") || "member"
    role = "member" if DynastyMembership::ONE_EACH.include?(role) && dynasty.members.any? { |_, taken| taken == role }
    dynasty.members << [ sim, role ]
  end

  def plan_tie(row)
    dynasty, other = [ row["Dynasty"], row["Other dynasty"] ].map { |name| name && look_up(name, dynasties_by_name, existing_dynasties) }
    kind = choice(row, "Relationship", "Relationship", labels(DynastyRelationship.kinds.keys), otherwise: "It will be skipped.")
    return unless dynasty && other && kind && !dynasty.equal?(other)
    return if [ dynasty, other ].none?(Group) # both were here before, so they stay as they are
    return if @ties.any? { |first, second, _| [ first, second ].all? { |one| one.equal?(dynasty) || one.equal?(other) } }

    @ties << [ dynasty, other, kind ]
  end

  def skill_names = @skill_names ||= Skill.pluck(:name)
  def dynasties_by_name = @dynasties_by_name ||= {}
  def existing_dynasties = @existing_dynasties ||= Dynasty.where(game_save: @save).order(id: :desc).to_h { |dynasty| [ key_for(dynasty.name), dynasty ] }

  def in_a_dynasty
    @in_a_dynasty ||= begin
      ids = DynastyMembership.where(sim: Sim.where(game_save: @save)).pluck(:sim_id)
      identity_set.merge(existing_sims.values.select { |sim| ids.include?(sim.id) })
    end
  end

  # --- Mods and CC ---

  # The library belongs to the player, so an entry that's already there is connected to this save, not added twice
  def plan_library_entry(row)
    return unless row["Name"]

    entry = LibraryEntry.new(library_match(row) || new_library_entry(row), yes?(row, "Required in this save", "Required"), [])
    return unless entry.record

    items(row["Used by"]).each do |text|
      target = used_by(text)
      target ? entry.used_by << target : missing(row, "Used by", text, "It won't be connected to #{row["Name"]}.")
    end

    @library << entry if entry.record.new_record? || new_connections?(entry)
  end

  def library_match(row)
    library.find { |mod| row["Link"] && mod.url == row["Link"] } ||
      library.find { |mod| key_for(mod.name) == key_for(row["Name"]) && Mod::KINDS[mod.kind] == row["Type"] && (mod.url.nil? || row["Link"].nil?) }
  end

  def new_library_entry(row)
    record = Mod.new(
      user: @import.user, name: row["Name"], creator: row["Creator"], url: row["Link"], notes: row["Notes"], installed: yes?(row, "Installed", "Installed"),
      kind: choice(row, "Type", "Mod type", Mod::KINDS.keys.index_by(&:itself), otherwise: "It will be CC.") || "cc",
      category: choice(row, "Category", "Category", Mod::CATEGORIES.index_by { |name| Import.simplify(name) }, otherwise: "It will be Other.") || "Other"
    )
    record if valid?(row, record)
  end

  # "Sim: Odessa Hartwell" becomes [ :sim_id, that Sim ]
  def used_by(text)
    kind, name = text.split(": ", 2)
    return unless name

    case kind
    when "Sim" then record = sim_called(name)
    when "Household" then record = look_up(name, homes_by_name, existing_households)
    when "Lot"
      lot, _, world = name.rpartition(", ")
      record = find_lot(lot, world)
    end
    [ ModAttachment::COLUMNS[kind.downcase], record ] if record
  end

  def new_connections?(entry)
    (entry.required && required_ids.exclude?(entry.record.id)) ||
      entry.used_by.any? { |column, record| attached.exclude?([ entry.record.id, column, record.id ]) }
  end

  def library = @existing_library ||= @import.user.mods.by_name.to_a
  def required_ids = @required_ids ||= ModRequirement.where(game_save: @save).pluck(:mod_id)

  def attached
    @attached ||= ModAttachment.in_save(@save).flat_map { |attachment|
      ModAttachment::COLUMNS.values.filter_map { |column| [ attachment.mod_id, column, attachment[column] ] if attachment[column] }
    }.to_set
  end

  # --- To-dos ---

  # One that's already in the save, word for word, isn't added again
  def plan_todo(row)
    return if row["To-do"].nil? || existing_todos.include?(key_for(row["To-do"]))

    kind = choice(row, "Kind", "Kind of to-do", labels(Todo::KINDS.keys), otherwise: "It will be Other.") || "other"
    record = Todo.new(body: row["To-do"], kind: kind, done: yes?(row, "Done", "Done"))
    return unless valid?(row, record, except: :game_save)

    @todos << [ record, *todo_about(row) ]
  end

  # [ :sim_id, that Sim ], or nothing when it's about the whole save.
  # An export says "Sim: Odessa Hartwell". In the template, just the name is enough.
  def todo_about(row)
    text = row["About"]
    return if text.nil? || text == "Whole save"

    world = World.find_by(name: text.delete_prefix("World: ")) if text.start_with?("World: ")
    (world && [ :world_id, world ]) || used_by(text) || about_called(text) || missing(row, "About", text, "The to-do will be about the whole save.")
  end

  # A Sim first, then a household, a world or a lot
  def about_called(name)
    if (sim = sim_called(name)) then [ :sim_id, sim ]
    elsif (household = look_up(name, homes_by_name, existing_households)) then [ :household_id, household ]
    elsif (world = World.all.find { |each| key_for(each.name) == key_for(name) }) then [ :world_id, world ]
    elsif (save_lot = find_lot(name, nil)) then [ :save_lot_id, save_lot ]
    else used_by("Lot: #{name}")
    end
  end

  def existing_todos = @existing_todos ||= Todo.where(game_save: @save).pluck(:body).map { |body| key_for(body) }.to_set

  # --- Holidays ---

  # One with the same name in the same season isn't added again
  def plan_holiday(row)
    return unless row["Holiday name"]

    season = choice(row, "Season", "Season", labels(Holiday::SEASONS).merge("autumn" => "fall"), otherwise: "The holiday will be skipped.")
    return if season.nil? || existing_holidays.include?([ season, key_for(row["Holiday name"]) ])

    day = number(row, "Day", 1..Holiday::LONGEST_SEASON, "Day of the season", otherwise: "It will be on day 1.") || 1
    day_off = choice(row, "Day off", "Day off", days_off, otherwise: "It will be Work and school.") || "everyone"
    holiday = Holiday.new(name: row["Holiday name"], season: season, day: day, day_off: day_off, notes: row["Notes"],
                          traditions: known(row, "Traditions", "Tradition", Holiday::TRADITIONS, among: entries(row["Traditions"])).first(Holiday::MAX_TRADITIONS),
                          own_traditions: items(row["Your own traditions"]).join("\n"))
    @holidays << holiday if valid?(row, holiday, except: :game_save)
  end

  # As the export writes them, and as the Fix menu does
  def days_off = labels(Holiday::DAYS_OFF.keys).merge(Holiday::DAYS_OFF.to_h { |key, name| [ Import.simplify(name), key ] })

  def existing_holidays = @existing_holidays ||= Holiday.where(game_save: @save).pluck(:season, :name).map { |season, name| [ season, key_for(name) ] }.to_set

  # --- Deaths ---

  # Only for Sims and pets this import adds. The ones already in the save stay as they are.
  def plan_death(row)
    return unless row["Name"] && row["Cause"]

    household = row["Last household"] && look_up(row["Last household"], homes_by_name, existing_households)
    who = row["Kind"] == "Pet" ? new_pet(row["Name"], household) : sim_called(row["Name"])
    return missing(row, "Graveyard", row["Name"], "Their death won't be added.") if who.nil? && row["Kind"] != "Pet"
    return if !who.is_a?(ImportPlan::Member) || @deaths.any? { |_, member| member.equal?(who) }

    save_lot = lot_in(row, "World", "Lot", "Their resting place will be left blank.")
    place = choice(row, "Laid to rest", "Laid to rest", resting_places)
    place = nil if save_lot.nil? && place != "gone"
    death = Death.new(cause: row["Cause"], happened: row["When"], ghost: yes?(row, "Playable ghost", "Playable ghost"), resting_place: place,
                      save_lot: save_lot, note: row["Note"], former_life_state: row["Life state before"])
    spouse = row["Marriage ended with"] && sim_called(row["Marriage ended with"])
    @deaths << [ death, who, household, spouse ] if valid?(row, death)
  end

  def new_pet(name, household)
    @pets.find { |member| key_for(member.record.name) == key_for(name) && member.home.equal?(household) && @deaths.none? { |_, taken| taken.equal?(member) } }
  end

  def resting_places = labels(Death::RESTING_PLACES.keys).merge(Death::RESTING_PLACES.to_h { |key, name| [ Import.simplify(name), key ] }).merge("homelot" => "other_lot", "noheadstone" => "gone")

  # --- Shared ---

  # An export writes lists as "Caring; Bold"
  def items(text) = text.to_s.split("; ").map(&:strip).compact_blank.uniq

  # Compares the objects themselves, because new Sims don't have an ID yet
  def identity_set = Set.new.compare_by_identity

  def remember(groups, by_name, group, row)
    groups << group
    by_name[key_for(group.record.name)] ||= group
    by_name[key_for("#{group.record.name} ##{row["ID"]}")] = group if row["ID"]
  end

  # --- Saving ---

  def save_places
    @lots.each(&:save!)
    @units.each { |save_lot, name, details| save_lot.units.create!(name: name, **details) }
  end

  def save_backup
    @lot_owners.each { |save_lot, home, _| save_lot.update!(owner_id: home.id) }
    @businesses.each { |business| business.record.update!(game_save: @save, owner_id: business.owner.id, save_lot_id: business.save_lot&.id) }
    @clubs.each { |club| save_club(club) }
    @dynasties.each { |dynasty| save_dynasty(dynasty) }
    @ties.each { |dynasty, other, kind| DynastyRelationship.create!(dynasty_id: dynasty.id, other_id: other.id, kind: kind) }
    @library.each { |entry| save_library_entry(entry) }
    @todos.each { |record, column, about| record.update!(game_save: @save, **(column ? { column => about.id } : {})) }
    @deaths.each { |death, who, household, spouse| save_death(death, who, household, spouse) }
    save_details
    save_holidays
  end

  # With the marriage it ended, so bringing them back to life can restore it
  def save_death(death, who, household, spouse)
    pair = spouse ? [ who.id, spouse.id ] : []
    marriage = Relationship.joins(:relationship_type).find_by(sim_id: pair, other_sim_id: pair, relationship_types: { name: "Late spouse" })
    death.update!((who.record.is_a?(Pet) ? :pet_id : :sim_id) => who.id, household_id: household&.id, relationship_id: marriage&.id)
  end

  # After the save's settings, because the seasons here might be shorter than the ones in the export
  def save_holidays
    game_save = GameSave.find(@save.id)

    @holidays.each do |holiday|
      holiday.fit_into(game_save.season_length)
      holiday.update!(game_save: game_save)
    end
  end

  # The leader and hangout go in last, and as they were. The club page already warns about a hangout that doesn't fit.
  def save_club(club)
    club.record.update!(game_save: @save)
    ClubMembership.insert_all!(club.members.map { |sim| { club_id: club.id, sim_id: sim.id } }) if club.members.any?
    club.record.update_columns(leader_id: club.leader&.id, hangout_lot_id: club.hangout_lot&.id, hangout_lot_type_id: club.hangout_type&.id)
  end

  def save_dynasty(dynasty)
    dynasty.record.update!(game_save: @save)
    rows = dynasty.members.map { |sim, role| { dynasty_id: dynasty.id, sim_id: sim.id, role: role } }
    DynastyMembership.insert_all!(rows) if rows.any?
  end

  def save_library_entry(entry)
    entry.record.save!
    entry.record.require_in(@save, true) if entry.required
    entry.used_by.each { |column, record| entry.record.mod_attachments.find_or_create_by!(column => record.id) }
  end

  # The save's own season, settings, house rules and default rental owner, but only the ones it doesn't have yet
  def save_details
    details = @import.backup_details
    game_save = GameSave.find(@save.id)
    owner = details["Default rental owner"] && look_up(details["Default rental owner"], homes_by_name, existing_households)
    season = details["Starting season"].to_s.downcase.presence_in(GameSave.starting_seasons.keys)

    game_save.starting_season = season if game_save.starting_season.blank?
    SaveSettings::SETTINGS.each { |setting, (label, choices)| game_save[setting] ||= choices.key(details[label]) }
    game_save.house_rules = details["House rules"] || details["Notes"] if game_save.house_rules.blank? # older exports say Notes
    game_save.default_rental_owner_id ||= owner&.id
    game_save.save!
  end
end
