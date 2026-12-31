require "test_helper"

class DeathsTest < ActionDispatch::IntegrationTest
  MODAL = { "Turbo-Frame" => "modal" }.freeze

  setup do
    sign_in_as users(:one)
    @save, @odessa, @fen, @lot = game_saves(:one), sims(:odessa), households(:willow_fen), save_lots(:crick_cabana)
    @old_age = Trait.create!(name: "Death by Old Age", kind: "bonus", category: "Death", ages: %w[elder], pack: "Base Game")
    @fire = Trait.create!(name: "Death by Fire", kind: "bonus", category: "Death", ages: %w[teen], pack: "Base Game")
    RelationshipType.find_or_create_by!(name: "Late spouse") do |type|
      type.assign_attributes(kind: "romance", feminine: "Late wife", masculine: "Late husband", reverse_name: "Late spouse", ages: %w[young_adult adult elder], pack: "Base Game")
    end
    @cemetery = LotType.create!(name: "Cemetery", category: "Parks and community")
  end

  test "a Sim at rest leaves their household and goes to the graveyard" do
    get sim_url(@odessa)
    assert_select ".record-actions a", "Record a death"
    get new_sim_death_url(@odessa), headers: MODAL
    assert_select "dialog select[name='death[cause_choice]'] option", text: "Old age"
    assert_equal %w[cemetery other_lot gone], css_select("dialog input[name='death[resting_place]']").map { |radio| radio["value"] }
    assert_select "dialog .rest-cemetery", /no cemeteries/

    record cause_choice: @old_age.id, happened: "Winter, year 4", note: "In the garden", resting_place: "gone"
    assert_redirected_to sim_url(@odessa)
    assert_nil @odessa.reload.household
    assert @odessa.at_rest?
    assert_includes @odessa.traits, @old_age
    assert_empty @odessa.trait_warnings
    assert_not_includes @save.sims.living, @odessa

    get sim_url(@odessa)
    assert_select ".memory-card.at-rest .facts", /Old age.*Winter, year 4.*Willow Fen.*Headstone destroyed/m
    assert_select ".crumbs a", "Graveyard"
    assert_select ".record-actions a", text: "Record a death", count: 0

    get graveyard_url
    assert_select ".headstone h2", "Odessa Hartwell"
    assert_select ".headstone-broken", 1
    assert_select ".sims-tabs a[aria-current=page]", "Graveyard (1)"

    get sims_url
    assert_select ".sim-list tbody tr", 1
    assert_select ".sims-tabs a[aria-current=page]", "Living Sims (1)"
  end

  test "a playable ghost stays in the household and with the living" do
    record cause_choice: @fire.id, ghost: "true"
    assert_equal [ @fen, "Ghost" ], @odessa.reload.then { |sim| [ sim.household, sim.life_state ] }
    assert_includes @save.sims.living, @odessa
    get graveyard_url
    assert_select ".headstone", 0

    patch sim_death_url(@odessa), params: { death: { cause_choice: @old_age.id, ghost: "false" } }
    assert_equal [ nil, "Spellcaster" ], @odessa.reload.then { |sim| [ sim.household, sim.life_state ] }
    assert_equal [ @old_age ], @odessa.traits.where(category: "Death").to_a
  end

  test "a marriage and clubs change only if they're checked, and coming back undoes the marriage" do
    alden = @save.sims.create!(first_name: "Alden", age: "elder", pronouns: "He / him")
    marriage = Relationship.create!(sim: @odessa, other_sim: alden, relationship_type: relationship_types(:spouse))
    club = clubs(:garden_society)
    get new_sim_death_url(@odessa), headers: MODAL
    assert_select "dialog label", "Make Alden a widower"

    record cause_choice: @old_age.id, widow: "1", leave_clubs: "1"
    assert_equal "Widowed", alden.reload.relationship_status
    assert_equal [ "Late wife", "Husband" ], [ marriage.reload.label_for(alden), marriage.label_for(@odessa.reload) ]
    assert_empty club.reload.club_memberships.where(sim: @odessa)
    assert_not_equal @odessa.id, club.leader_id

    delete sim_death_url(@odessa)
    assert_equal @fen, @odessa.reload.household
    assert_nil @odessa.death
    assert_not_includes @odessa.traits, @old_age
    assert_equal "Married", alden.reload.relationship_status
  end

  test "leaving both unchecked keeps them" do
    alden = @save.sims.create!(first_name: "Alden", age: "elder")
    Relationship.create!(sim: @odessa, other_sim: alden, relationship_type: relationship_types(:spouse))
    assert_no_difference("ClubMembership.count") { record cause_choice: @old_age.id, widow: "0", leave_clubs: "0" }
    assert_equal "Married", alden.reload.relationship_status
  end

  test "resting places, and the cemetery's own list" do
    @lot.update!(name: "Oakmere Cemetery", lot_type: @cemetery)
    record cause_choice: "other", own_cause: "Lost at sea", resting_place: "cemetery", cemetery_id: @lot.id
    assert_equal [ "Lost at sea", @lot ], @odessa.reload.death.then { |death| [ death.cause, death.save_lot ] }

    get graveyard_url
    assert_select ".epitaph", /Lost at sea\s*Oakmere Cemetery/
    get save_lot_url(@lot)
    assert_select ".card", /Laid to rest here.*Odessa Hartwell/m

    @lot.update!(lot_type: lot_types(:gym))
    get save_lot_url(@lot)
    assert_select "h2", text: "Laid to rest here", count: 0
  end

  test "their home comes first among the other lots, and cemeteries aren't there" do
    @fen.update!(save_lot: @lot)
    lot = Lot.create!(world: @lot.world, name: "Old churchyard", lot_type: @cemetery)
    grave = @save.save_lots.create!(lot: lot, name: lot.name, lot_type: @cemetery)
    get new_sim_death_url(@odessa), headers: MODAL
    assert_select "dialog #death_save_lot_id optgroup:first-child[label=Home] option", "Crick Cabana"
    assert_select "dialog #death_save_lot_id option", text: grave.name, count: 0
    assert_select "dialog #death_cemetery_id option", "Old churchyard (Willow Creek)"

    record cause_choice: @old_age.id, resting_place: "other_lot", save_lot_id: @lot.id, cemetery_id: grave.id
    assert_equal @lot, @odessa.reload.death.save_lot
    get graveyard_url
    assert_select ".epitaph", /At home, Crick Cabana/
  end

  test "deleting a household asks about its headstones" do
    record cause_choice: @old_age.id
    Death.for(pets(:clover), cause: "Old age").record!
    get confirm_destroy_household_url(@fen), headers: MODAL
    assert_select "dialog legend", /Odessa Hartwell and Clover are in the graveyard/

    [ {}, { headstones: "move", move_to: "" }, { headstones: "move", move_to: households(:other_player).id } ].each do |answer|
      assert_no_difference("Household.count") { delete household_url(@fen), params: answer }
      assert_response :unprocessable_content
    end

    vatore = households(:vatore)
    delete household_url(@fen), params: { headstones: "move", move_to: vatore.id }
    assert_redirected_to households_url
    assert_equal [ vatore, vatore ], [ @odessa.reload.death.household, pets(:clover).reload.household ]

    assert_difference -> { Sim.count } => -1, -> { Pet.count } => -1, -> { Death.count } => -2 do
      delete household_url(vatore), params: { headstones: "delete" }
    end
  end

  test "keeps the pop-up open when something's missing" do
    [ { cause_choice: "" }, { cause_choice: "other", own_cause: " " }, { cause_choice: @old_age.id, resting_place: "other_lot", save_lot_id: "" },
      { cause_choice: @old_age.id, resting_place: "cemetery" } ].each do |details|
      record(**details)
      assert_response :unprocessable_content, details.inspect
    end
    assert_nil @odessa.reload.death
    assert_equal @fen, @odessa.household
  end

  test "pets die too, and stop counting in their household" do
    clover = pets(:clover)
    before = @fen.member_count
    get edit_pet_url(clover), headers: MODAL
    assert_select "dialog a[href='#{new_pet_death_path(clover)}']", "Record a death"
    get new_pet_death_url(clover), headers: MODAL
    assert_select "dialog input[name='death[ghost]']", 0

    post pet_death_url(clover), params: { death: { cause_choice: "other", own_cause: "Old age" } }
    assert_redirected_to household_url(@fen)
    fen = Household.find(@fen.id)
    assert_equal before - 1, fen.member_count
    assert_not_includes fen.pets, clover

    get graveyard_url
    assert_select ".headstone-pet", /Clover\s*Golden retriever\s*Old age/
    get edit_pet_death_url(clover), headers: MODAL
    assert_select "dialog button", "Bring Clover back to life"
    delete pet_death_url(clover)
    assert_includes Household.find(@fen.id).pets, clover
  end

  test "can be hidden, and other players' Sims are out of reach" do
    users(:one).update!(hidden_parts: %w[deaths])
    get sim_url(@odessa)
    assert_select "a", text: "Record a death", count: 0
    get sims_url
    assert_select ".sims-tabs", 0

    post sim_death_url(sims(:other_player)), params: { death: { cause_choice: @old_age.id } }
    assert_response :not_found
  end

  private

  def record(**details) = post(sim_death_url(@odessa), params: { death: details })
end
