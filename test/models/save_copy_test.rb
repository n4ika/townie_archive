require "test_helper"

class SaveCopyTest < ActiveSupport::TestCase
  setup do
    @save = game_saves(:one)
    @odessa = sims(:odessa)
    @mira = sims(:mira)
    @fen = households(:willow_fen)
    @vatore = households(:vatore)
    @lot = save_lots(:crick_cabana)
  end

  test "copies everything, connected to itself" do
    fill_the_save
    [ "sim-#{@odessa.id}", "household-#{@fen.id}", "lot-#{@lot.id}", "" ].each { |key| @save.todos.create!(body: "About #{key}", about_key: key) }
    @save.update!(house_rules: "Be kind", lifespan: "short", season_length: 7)
    @save.holidays.create!(name: "Harvestfest", season: "fall", day: 5, traditions: [ "Grand Meal" ])
    Death.for(@odessa, cause: "Lost at sea", ghost: true, resting_place: "other_lot", save_lot: @lot).record!
    copy = duplicate

    copied = Death.in_save(copy).sole
    assert_equal [ "Lost at sea", copy, copy ], [ copied.cause, copied.sim.game_save, copied.save_lot.game_save ]
    assert_equal "Willow Fen", copied.household.name
    assert_equal [ "Harvestfest", 5, [ "Grand Meal" ] ], copy.holidays.sole.then { |holiday| [ holiday.name, holiday.day, holiday.traditions ] }
    assert_equal [ "Copy of Oakmere Legacy", "spring" ], [ copy.name, copy.starting_season ]
    assert_equal [ "Be kind", "short", 7 ], [ copy.house_rules, copy.lifespan, copy.season_length ]
    assert_equal [ "Odessa Hartwell", "Willow Fen", "The Nook", nil ], copy.todos.order(:id).map { |todo| todo.about&.name }
    assert copy.todos.filter_map(&:about).all? { |about| about.game_save == copy }
    odessa = copy.sims.find_by!(first_name: "Odessa")
    fen = copy.households.find_by!(name: "Willow Fen")
    lot = copy.save_lots.find_by!(lot: @lot.lot)
    club = copy.clubs.sole
    dynasty = copy.dynasties.find_by!(name: "Hartwell Legacy")

    assert_equal [ "The Nook", "completed", 48_000 ], [ lot.name, lot.build_status, lot.value ]
    assert_equal [ "FernBuilds", "Willow Crafts", "Willow Crafts" ], [ lot, fen, odessa ].map(&:creator)
    assert fen.status_paused?
    assert_equal [ lot, lot.units.sole ], [ fen.save_lot, fen.unit ]
    assert_equal copy.households.find_by!(name: "Vatore household"), lot.owner
    assert_equal lot.owner, copy.default_rental_owner
    assert_equal @fen.pets.pluck(:name).sort, fen.pets.pluck(:name).sort

    assert_equal fen, odessa.household
    assert_equal "Silver Thread", odessa.small_businesses.sole.name
    assert_equal [ odessa, lot ], [ club.leader, club.hangout_lot ]
    assert_equal [ odessa ], club.sims.to_a
    assert_equal [ "Teen" ], club.requirements.pluck(:value)

    assert_equal odessa, dynasty.head
    assert_equal [ 2, 6, %w[Caring] ], [ dynasty.generation, dynasty.prestige, dynasty.ideals ]
    assert_equal [ "Marlowe Line" ], dynasty.rivals.map(&:name)
    assert_equal [ copy ], dynasty.rivals.map(&:game_save)

    assert mods(:clutter).required_in?(copy)
    assert_equal [ mods(:cheat_menu) ], ModAttachment.of(odessa).map(&:mod)
  end

  test "leaves the original alone" do
    fill_the_save
    before = snapshot(@save)
    copy = duplicate
    assert_equal before, snapshot(@save)

    copy.destroy!
    assert_equal before, snapshot(@save)
  end

  test "parts that are left out leave blanks, not links to the original" do
    fill_the_save

    copy = duplicate(parts: %w[sims])
    assert_equal 2, copy.sims.count
    assert_empty copy.sims.where.not(household_id: nil)
    assert_equal "Crick Cabana", copy.save_lots.find_by!(lot: @lot.lot).name
    assert_empty copy.clubs

    copy = duplicate(parts: %w[households clubs dynasties mods])
    assert_equal [ nil, nil ], copy.households.find_by!(name: "Willow Fen").then { |fen| [ fen.save_lot_id, fen.unit_id ] }
    assert_equal [ nil, nil ], copy.clubs.sole.then { |club| [ club.leader_id, club.hangout_lot_id ] }
    assert_empty copy.clubs.sole.sims
    assert_nil copy.dynasties.find_by!(name: "Hartwell Legacy").head
    assert_empty ModAttachment.in_save(copy)

    copy = duplicate(parts: %w[lots])
    assert_equal [ "The Nook", nil ], copy.save_lots.find_by!(lot: @lot.lot).then { |lot| [ lot.name, lot.owner_id ] }

    @save.todos.create!(body: "Max the Logic skill", about_key: "sim-#{@odessa.id}")
    copy = duplicate(parts: [])
    assert_nil copy.todos.sole.about
    assert_empty copy.sims
    assert_empty copy.households
  end

  test "needs a name" do
    copy = SaveCopy.new(@save, name: " ")
    assert_no_difference("GameSave.count") { assert_not copy.save }
    assert copy.game_save.errors.any?
  end

  private

  def duplicate(**options)
    SaveCopy.new(@save, **options).tap { |copy| assert copy.save }.game_save.reload
  end

  # A rental with an owner and a tenant, a business, a club, two rival dynasties and some mods
  def fill_the_save
    @lot.update!(name: "The Nook", lot_type: lot_types(:rental), build_status: "completed", value: 48_000, creator: "FernBuilds", owner: @vatore)
    @fen.update!(status: "paused")
    [ @fen, @odessa ].each { |record| record.update!(creator: "Willow Crafts") }
    @fen.update!(home_choice: "unit-#{@lot.units.create!(name: "Unit 1").id}")
    @save.update!(default_rental_owner: @vatore)
    @odessa.small_businesses.create!(game_save: @save, name: "Silver Thread")

    club = clubs(:garden_society)
    club.requirements.create!(kind: "age", value: "Teen")
    club.update_columns(hangout_lot_id: @lot.id)

    rival = @save.dynasties.create!(name: "Marlowe Line", head_id: @mira.id)
    DynastyRelationship.create!(dynasty: rival, other: dynasties(:hartwell), kind: "rival")
    mods(:cheat_menu).mod_attachments.create!(record: @odessa)
  end

  def snapshot(save)
    [ save.reload.attributes, *[ save.save_lots, save.households, save.sims, save.clubs, save.dynasties ].map { |records| records.order(:id).map(&:attributes) },
      ClubMembership.where(club: save.clubs).count, ModAttachment.in_save(save).count, DynastyRelationship.where(dynasty: save.dynasties).count ]
  end
end
