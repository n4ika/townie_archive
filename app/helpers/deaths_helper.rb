module DeathsHelper
  # What each headstone's outline looks like, on a 200 by 290 drawing. A pet's is 130 by 190.
  STONE_SHAPES = {
    "arch" => "M0 290V100A100 100 0 0 1 200 100V290Z",
    "shoulder" => "M0 290V72Q0 52 20 52H36Q44 0 100 0Q156 0 164 52H180Q200 52 200 72V290Z",
    "gothic" => "M0 290V112Q12 40 100 0Q188 40 200 112V290Z",
    "heart" => "M0 290V84C0 4 76 -14 100 36C124 -14 200 4 200 84V290Z",
    "broken" => "M0 290V58L26 70L44 40L72 54L92 22L118 40L140 14L168 34L200 20V290Z",
    "pet" => "M0 190V60A65 60 0 0 1 130 60V190Z"
  }.freeze

  def death_path_for(record) = record.is_a?(Pet) ? pet_death_path(record) : sim_death_path(record)

  # Who's at rest in the open save, looked up once for each page
  def at_rest?(sim)
    @at_rest_ids ||= {}
    @at_rest_ids[sim.game_save_id] ||= Death.in_save(sim.game_save_id).at_rest.pluck(:sim_id).to_set
    @at_rest_ids[sim.game_save_id].include?(sim.id)
  end

  # "Elder, Spellcaster", or a pet's breed or species
  def death_subject(record)
    return record.breed.presence || record.species.humanize if record.is_a?(Pet)

    [ record.age.humanize, (record.life_state unless record.life_state == "Sim") ].compact.join(", ")
  end

  # On a headstone. Nothing if the player hasn't said.
  def resting_words(death)
    return "Headstone destroyed" if death.rests_gone?
    return unless death.save_lot

    death.at_home? ? "At home, #{death.save_lot.name}" : death.save_lot.name
  end

  # In the menu, "other" is last
  def cause_options(death)
    causes = Death.causes.for_player(Current.user, keep: death.cause_choice.to_i)
    causes = causes.where(name: "Death by Old Age") if death.pet
    options = causes.map { |trait| [ Death.in_words(trait.name), trait.id.to_s ] }
    options_for_select(options + [ [ "Something else", Death::OTHER ] ], death.cause_choice)
  end

  # The save's cemeteries, with the one that's chosen even if its lot type has changed since
  def cemetery_options(death)
    lots = resting_lots(death).select { |lot| lot.lot_type&.cemetery? || (death.rests_cemetery? && lot.id == death.save_lot_id) }
    options_for_select(lots.map { |lot| [ "#{lot.name} (#{lot.world.name})", lot.id ] }, death.cemetery_id&.to_i)
  end

  # Their home first, then the other lots in its world, then the rest of the worlds. Cemeteries have their own menu.
  def resting_lot_options(death)
    home = death.household&.save_lot
    worlds = resting_lots(death).reject { |lot| lot.lot_type&.cemetery? || lot.id == home&.id }.group_by { |lot| lot.world.name }.sort
    nearby, others = worlds.partition { |world, _| world == home&.world&.name }
    groups = (nearby + others).map { |world, lots| [ world, lots.map { |lot| [ lot.name, lot.id ] } ] }
    groups.unshift([ "Home", [ [ home.name, home.id ] ] ]) if home

    grouped_options_for_select(groups, death.save_lot_id)
  end

  def resting_lots(death) = @resting_lots ||= death.game_save.shown_lots.includes(:lot_type, lot: :world).order(:name, :id).to_a

  # "a widow", going by their pronouns
  def widowed(sim)
    case sim.pronouns.to_s.downcase
    when /\Ashe\b/ then "a widow"
    when /\Ahe\b/ then "a widower"
    else "widowed"
    end
  end
end
