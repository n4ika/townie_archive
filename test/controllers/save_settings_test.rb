require "test_helper"

class SaveSettingsTest < ActionDispatch::IntegrationTest
  MODAL = { "Turbo-Frame" => "modal" }.freeze

  setup do
    sign_in_as users(:one)
    @user = users(:one)
    @save = game_saves(:one)
  end

  test "the empty card offers to add settings or hide it" do
    get root_url
    assert_select "#save-settings a[href='#{edit_game_save_settings_path(@save)}'][data-turbo-frame=modal]", "Add settings"
    assert_select "#save-settings button", "Hide this"
    assert_select "#save-settings .house-rules", 0
    assert_select ".dashboard-jumps a[href='#save-settings']", "Save settings"
  end

  test "Hide this hides only that card, and Choose what shows brings it back" do
    @user.update!(hidden_parts: %w[sims])
    delete shown_parts_url, params: { part: "save-settings" }
    assert_redirected_to root_url
    assert_equal %w[save-settings sims], @user.reload.hidden_parts.sort

    get root_url
    assert_select "#save-settings", 0

    patch shown_parts_url, params: { shown: [ "", *ShownParts::ALL ] }
    get root_url
    assert_select "#save-settings", 1
  end

  test "hiding something that doesn't exist does nothing" do
    delete shown_parts_url, params: { part: "admin" }
    assert_empty @user.reload.hidden_parts
  end

  test "saves the settings, and shows only what's filled in" do
    get edit_game_save_settings_url(@save), headers: MODAL
    assert_select "dialog select", 5
    assert_select "dialog textarea[name='game_save[house_rules]']", 1

    patch game_save_settings_url(@save), params: { game_save: { lifespan: "long", season_length: "14", played_aging: "active", unplayed_aging: "", neighborhood_stories: "",
                                                               house_rules: "- No money cheats\r\n\r\nSee https://example.com/rules", name: "Sneaky" } }
    assert_redirected_to root_url
    assert_equal "Oakmere Legacy", @save.reload.name

    get root_url
    assert_select "#save-settings .row-list li", 3
    assert_select "#save-settings .row-list li", /Played Sims age\s*Only the active household/
    assert_select "#save-settings .row-list strong", "14 days"
    assert_select ".house-rules li", 2
    assert_select ".house-rules li", "No money cheats"
    assert_select ".house-rules li a[href='https://example.com/rules']", 1
    assert_select "#save-settings button", { text: "Hide this", count: 0 }
    assert_select "#save-settings .card-heading a", "Change"
  end

  test "notes from before show as house rules, and a long one is cut" do
    @save.update!(notes: Array.new(20) { |n| "Rule #{n}" }.join("\n"))
    get root_url
    assert_select ".house-rules button.read-more", "Read more"
    assert_select "#save-settings .card p", /No lifespan/
  end

  test "a choice that isn't in the menu is refused" do
    patch game_save_settings_url(@save), headers: MODAL, params: { game_save: { lifespan: "forever" } }
    assert_response :unprocessable_content
    assert_nil @save.reload.lifespan
  end

  test "cannot change another player's save" do
    patch game_save_settings_url(game_saves(:two)), params: { game_save: { lifespan: "long" } }
    assert_response :not_found
  end

  test "adding or editing a save has no notes box" do
    [ new_game_save_url, edit_game_save_url(@save) ].each do |address|
      get address, headers: MODAL
      assert_select "dialog textarea", 0
    end
  end
end
