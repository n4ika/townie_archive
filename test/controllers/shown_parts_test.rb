require "test_helper"

class ShownPartsTest < ActionDispatch::IntegrationTest
  MODAL = { "Turbo-Frame" => "modal" }.freeze

  setup do
    sign_in_as users(:one)
    @user = users(:one)
    @household = households(:willow_fen)
    @dynasty = dynasties(:hartwell)
  end

  test "everything shows until a player hides it" do
    assert_empty @user.hidden_parts
    get edit_shown_parts_url, headers: MODAL
    assert_select "dialog input[type=checkbox][checked]", ShownParts::ALL.size

    get account_url
    assert_select ".setting-row", /What shows\s*Everything/
    assert_select "a[href='#{edit_shown_parts_path}'][data-turbo-frame=modal]", 1
  end

  test "saves what's unchecked, goes back to the page, and ignores made-up parts" do
    patch shown_parts_url, params: { shown: [ "", *ShownParts::ALL - %w[sims], "admin" ] }, headers: { "Referer" => root_url }
    assert_redirected_to root_url
    assert_equal %w[sims], @user.reload.hidden_parts
    assert_empty users(:two).hidden_parts

    get account_url
    assert_select ".setting-row", /What shows\s*1 thing hidden/

    patch shown_parts_url, params: { shown: [ "", *ShownParts::ALL ] }
    assert_empty @user.reload.hidden_parts
  end

  test "hidden dashboard sections leave the page and the jump links" do
    hide "population", "sims"
    get root_url
    assert_select "section#population, section#sims", 0
    assert_select "section#totals, section#households, section#dynasties-clubs, section#worlds-lots", 4
    assert_select ".dashboard-jumps a", 4
    assert_select ".dashboard-jumps a[href='#sims']", 0
  end

  test "the dashboard still works with every section hidden" do
    hide(*ShownParts::DASHBOARD.keys)
    get root_url
    assert_response :success
    assert_select ".dashboard-jumps", 0
    assert_select ".app-main a[href='#{edit_shown_parts_path}']", 1
  end

  test "hiding household status takes away the tag, the fact, the menu and the field" do
    @household.update!(status: "paused")
    hide "household-status"

    get households_url, params: { status: "finished" }
    assert_select "tbody th a", @household.name
    assert_select "tbody th .chip, select[name=status]", 0
    get household_url(@household)
    assert_select ".record-heading .chip", text: "Paused", count: 0
    assert_select ".facts dt", text: "Status", count: 0

    get edit_household_section_url(@household, "basics"), headers: MODAL
    assert_select "dialog select[name='household[status]']", 0
    patch household_section_url(@household, "basics"), params: { household: { generation: "2" } }
    assert @household.reload.status_paused?
  end

  test "hiding rental details keeps them, and the unit's value still shows" do
    lot = save_lots(:crick_cabana)
    lot.update!(lot_type: lot_types(:rental))
    unit = lot.units.create!(name: "Unit 1", value: 48_000, rent_per_day: 65, lease_days: 7, rating: 3, rules: [ "No Pets" ])
    hide "rental-details"

    get save_lot_url(lot)
    assert_select ".unit-list .chip, .stars", 0
    assert_select ".row-note", "Worth §48,000"

    get edit_unit_url(unit), headers: MODAL
    assert_select "dialog #unit_value", 1
    assert_select "dialog #unit_rent_per_day, dialog #unit_lease_days, dialog #unit_rating, dialog .unit-rules", 0
    patch unit_url(unit), params: { unit: { name: "Loft", value: "50000" } }
    assert_equal [ "Loft", 65, 7, 3, [ "No Pets" ] ], unit.reload.then { |saved| [ saved.name, saved.rent_per_day, saved.lease_days, saved.rating, saved.rules ] }
  end

  test "hiding prestige and unity takes them off the list, the page and the form" do
    hide "dynasty-levels"
    # Ashgrove comes first by name, and last by prestige
    @dynasty.game_save.dynasties.create!(name: "Ashgrove")

    get dynasties_url, params: { sort: "prestige" }
    assert_select "th, dt", text: /Prestige|Unity/, count: 0
    assert_select "select[name=sort] option", { text: /Prestige|Unity/, count: 0 }
    assert_equal [ "Ashgrove", @dynasty.name ], css_select("tbody th a").map(&:text)

    get dynasty_url(@dynasty)
    assert_select ".level", 0
    assert_select "h2", "Ideals and skills"

    get new_dynasty_url, headers: MODAL
    assert_select "dialog #dynasty_prestige, dialog #dynasty_unity", 0
    post dynasties_url, params: { dynasty: { name: "Fenwick", generation: "1", head_id: "" } }
    assert_equal 1, Dynasty.find_by(name: "Fenwick").prestige
  end

  test "changing what shows needs an account" do
    sign_out
    patch shown_parts_url, params: { shown: [ "" ] }
    assert_redirected_to new_session_url
  end

  private

  def hide(*parts) = @user.update!(hidden_parts: parts)
end
