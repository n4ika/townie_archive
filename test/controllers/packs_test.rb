require "test_helper"

class PacksTest < ActionDispatch::IntegrationTest
  MODAL = { "Turbo-Frame" => "modal" }.freeze

  setup do
    sign_in_as users(:one)
    @user, @save, @odessa = users(:one), game_saves(:one), sims(:odessa)
    @valley = worlds(:del_sol_valley)
  end

  test "everything is on until a player turns it off" do
    get edit_packs_url, headers: MODAL
    assert_select "dialog input[name='packs[]'][checked]", PackChoices::ALL_PACKS.size
    assert_select "dialog input[name='worlds[]'][checked]", World.count
    get account_url
    assert_select ".setting-row", /Packs and worlds\s*Every pack/
  end

  test "a pack that's off takes its world, lots and choices with it" do
    get worlds_url
    assert_select ".app-main a", @valley.name

    turn_off "Get Famous", "Vampires"
    assert_equal [ "Get Famous", "Vampires" ], @user.reload.packs_off
    assert_empty users(:two).packs_off
    get worlds_url
    assert_select ".app-main a", text: @valley.name, count: 0
    assert_select ".app-main p", /1 world is hidden/
    assert_equal @save.save_lots.count - 1, Dashboard.new(GameSave.find(@save.id)).lot_count

    get edit_sim_section_url(@odessa, "basics"), headers: MODAL
    assert_select "dialog option", text: "Vampire", count: 0
    assert_select "dialog option", "Spellcaster"

    get account_url
    assert_select ".setting-row", /Packs and worlds\s*44 of 46 packs/
  end

  test "what's already used stays" do
    @odessa.update!(life_state: "Vampire")
    save_lots(:studio).update_columns(name: "My studio")
    turn_off "Get Famous", "Vampires"

    get edit_sim_section_url(@odessa, "basics"), headers: MODAL
    assert_select "dialog option[selected]", "Vampire"
    get worlds_url
    assert_select ".app-main a", @valley.name
    get edit_packs_url, headers: MODAL
    assert_select "dialog [data-used=true] label", /#{@valley.name}/
  end

  test "a single world can be hidden" do
    patch packs_url, params: { packs: PackChoices::ALL_PACKS, worlds: World.ids - [ @valley.id ] }
    get worlds_url
    assert_select ".app-main a", text: @valley.name, count: 0
    get account_url
    assert_select ".setting-row", /Every pack, 1 world hidden/
  end

  test "a choice from several packs stays while one of them is on" do
    shared = Career.create!(name: "Shared career", kind: "Full-time", pack: "City Living, Eco Lifestyle", ages: %w[adult])
    @user.packs_off = [ "City Living" ]
    assert_includes Career.for_player(@user), shared
    @user.packs_off = [ "City Living", "Eco Lifestyle" ]
    assert_not_includes Career.for_player(@user), shared
    assert_includes Career.for_player(@user, keep: shared.id), shared
  end

  test "university goes with Discover University, unless the Sim is studying" do
    turn_off "Discover University"
    get sim_url(@odessa)
    assert_select "h2", text: "University", count: 0
    @odessa.update!(university_status: "graduated")
    get sim_url(@odessa)
    assert_select "h2", "University"
  end

  test "clubs and dynasties hide with their packs, and nothing is deleted" do
    turn_off "Get Together"
    get root_url
    assert_select ".nav-link", text: "Clubs", count: 0
    assert_select ".nav-link", "Dynasties"
    assert_select "#dynasties-clubs h2", "Dynasties"
    assert_select "#add-menu strong", text: "Add a club", count: 0
    get sim_url(@odessa)
    assert_select "h2", text: "Clubs", count: 0
    assert_select "h2", "Dynasty"

    assert_no_difference([ "Club.count", "Dynasty.count" ]) { turn_off "Get Together", "Royalty & Legacy" }
    get root_url
    assert_select "#dynasties-clubs, a[href='#dynasties-clubs']", 0
    assert_select ".scraps-4 .stat", 4
    get sims_url
    assert_select "th", text: /Dynasty|Clubs/, count: 0
    assert_select ".app-main label", text: "Dynasty", count: 0
    get search_url(q: "Garden"), headers: MODAL
    assert_select ".search-result", text: /Garden Society/, count: 0

    turn_off
    get root_url
    assert_select ".nav-link", "Clubs"
    assert_select "#dynasties-clubs h2", "Dynasties & clubs"
  end

  test "every pack in the game's data is on the list" do
    data = Dir[Rails.root.join("db/seeds/*.yml")].flat_map { |file| YAML.load_file(file).filter_map { |row| row["pack"] if row.is_a?(Hash) } }
    assert_empty data.flat_map { |packs| packs.split(", ") }.uniq - [ "Base Game", "Multiple Packs" ] - PackChoices::ALL_PACKS
  end

  private

  def turn_off(*packs)
    patch packs_url, params: { packs: [ "", *PackChoices::ALL_PACKS - packs ], worlds: [ "", *World.ids ] }
  end
end
