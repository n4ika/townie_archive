require "test_helper"

# Who made a Sim, household or lot
class CreatorsTest < ActionDispatch::IntegrationTest
  MODAL = { "Turbo-Frame" => "modal" }.freeze

  setup do
    sign_in_as users(:one)
    @odessa, @fen, @lot = sims(:odessa), households(:willow_fen), save_lots(:crick_cabana)
  end

  test "a creator is added from The basics, and shows on the page" do
    { @odessa => [ edit_sim_section_url(@odessa, "basics"), sim_section_url(@odessa, "basics") ],
      @fen => [ edit_household_section_url(@fen, "basics"), household_section_url(@fen, "basics") ],
      @lot => [ basics_save_lot_url(@lot), save_lot_url(@lot) ] }.each do |record, (form, address)|
      name = record.model_name.param_key

      get polymorphic_url(record)
      assert_select ".facts dt", text: "Creator", count: 0

      get form, headers: MODAL
      assert_select "dialog input[name='#{name}[creator]'][maxlength='100']"

      patch address, headers: MODAL, params: { popup: "basics", name => { creator: "  Willow   Crafts " } }
      assert_equal "Willow Crafts", record.reload.creator
      get polymorphic_url(record)
      assert_select ".facts div", /Creator\s*Willow Crafts/
    end
  end

  test "a new Sim or household can have a creator from the start" do
    get new_sim_url, headers: MODAL
    assert_select "dialog input[name='sim[creator]']", 1
    get new_household_url, headers: MODAL
    assert_select "dialog input[name='household[creator]']", 1

    post sims_url, params: { sim: { first_name: "Posy", age: "adult", life_state: "Sim", creator: "FernBuilds" } }
    post households_url, params: { household: { name: "The Vales", generation: 1, creator: "FernBuilds" } }
    assert_equal %w[FernBuilds FernBuilds], [ Sim.find_by!(first_name: "Posy").creator, Household.find_by!(name: "The Vales").creator ]
  end

  test "resetting a lot clears its creator" do
    @lot.update!(creator: "FernBuilds")
    patch reset_save_lot_url(@lot)
    assert_nil @lot.reload.creator
  end

  test "a blank creator is no creator, and a long one isn't saved" do
    @odessa.update!(creator: " ")
    assert_nil @odessa.creator
    assert_not @odessa.update(creator: "a" * 101)
  end

  test "links in notes work on every page that has them" do
    [ @odessa, @fen, @lot, mods(:clutter) ].each do |record|
      record.update_columns(notes: "From https://example.com/pack.")
      get polymorphic_url(record)
      assert_select ".about-paper .notes a[href='https://example.com/pack'][target=_blank]", "https://example.com/pack"
    end

    clubs(:garden_society).update_columns(description: "See https://example.com/club")
    get club_url(clubs(:garden_society))
    assert_select ".notes a[href='https://example.com/club']"
  end

  test "links work in the pop-up of a long note" do
    @odessa.update_columns(notes: "#{"Remember the cake. " * 60}https://example.com/recipe")
    get sim_url(@odessa)
    assert_select ".about-paper > .notes a", 0
    assert_select "#whole-note .notes a[href='https://example.com/recipe']"
  end
end
