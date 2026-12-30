require "test_helper"

class CalendarsTest < ActionDispatch::IntegrationTest
  MODAL = { "Turbo-Frame" => "modal" }.freeze

  setup do
    sign_in_as users(:one)
    @save = game_saves(:one)
  end

  test "asks how long the seasons are first, then shows a blank year" do
    get calendar_url
    assert_select ".calendar-setup input[type=radio]", 3
    assert_select ".season", 0

    patch calendar_url, params: { game_save: { season_length: "14" } }
    assert_redirected_to calendar_url
    assert_equal 14, @save.reload.season_length

    get calendar_url
    assert_select ".season", 4
    assert_select "#fall td", 14
    assert_select "td.holiday", 0
    assert_select ".calendar-length", /14-day seasons, 56 days in a year/
    assert_select ".nav-link[aria-current=page]", "Calendar"
    assert_select ".jump-bar", 0
  end

  test "a length that isn't in the game is ignored" do
    patch calendar_url, params: { game_save: { season_length: "10" } }
    assert_nil @save.reload.season_length
  end

  test "adds a holiday from an empty day, and opens it" do
    @save.update!(season_length: 14)
    get new_holiday_url(season: "fall", day: 12), headers: MODAL
    assert_select "dialog select[name='holiday[season]'] option[selected][value=fall]", 1
    assert_select "dialog select[name='holiday[day]'] option[selected]", "12, Thursday"
    assert_select "dialog select[name='holiday[day]'] option", 14
    assert_select "dialog input[type=checkbox]", Holiday::TRADITIONS.size

    post holidays_url, params: { holiday: { name: "Harvestfest", season: "fall", day: "12", day_off: "school", own_traditions: "- Visit the cemetery\r\n",
                                           notes: "", traditions: [ "", "Grand Meal", "Decorate" ] } }
    assert_redirected_to calendar_url(anchor: "fall")

    get calendar_url
    assert_select "#fall td.holiday a", "Harvestfest"
    assert_select "#fall td.holiday small", "No school"
    assert_select "#fall .season-list li", /Harvestfest.*No school.*Day 12/m

    get holiday_url(@save.holidays.sole), headers: MODAL
    assert_select "dialog .dialog-subtitle", "Fall, day 12, a Thursday"
    assert_equal [ "Decorate", "Grand Meal", "Visit the cemetery" ], css_select("dialog li").map { |item| item.text.strip }
  end

  test "keeps the pop-up open when something's wrong" do
    @save.update!(season_length: 7)
    [ { name: "" }, { day: "9" }, { traditions: Holiday::TRADITIONS.first(6) }, { traditions: [ "Made up" ] }, { season: "monsoon" } ].each do |mistake|
      post holidays_url, headers: MODAL, params: { holiday: { name: "Bunny Day", season: "spring", day: "3", day_off: "nobody", traditions: [ "" ] }.merge(mistake) }
      assert_response :unprocessable_content, mistake.inspect
    end
    assert_empty @save.holidays
  end

  test "edits and deletes" do
    holiday = add "Spooky Day", "fall", 7, traditions: [ "Wear Costumes" ]
    get edit_holiday_url(holiday), headers: MODAL
    assert_select "dialog input[value='Wear Costumes'][checked]", 1
    patch holiday_url(holiday), params: { holiday: { name: "Halloween", traditions: [ "" ] } }
    assert_equal [ "Halloween", [] ], holiday.reload.then { |saved| [ saved.name, saved.traditions ] }
    assert_difference("Holiday.count", -1) { delete holiday_url(holiday) }
  end

  test "shorter seasons move late holidays to the same weekday in the last week" do
    @save.update!(season_length: 28)
    late, early = add("Harvestfest", "fall", 26), add("Love Day", "spring", 6) # both days are the 5th or 6th of their week
    patch calendar_url, params: { game_save: { season_length: "14" } }
    assert_equal [ 12, 6 ], [ late, early ].map { |holiday| holiday.reload.day }
    assert_equal "Thursday", late.weekday

    patch game_save_settings_url(@save), params: { game_save: { season_length: "7" } }
    assert_equal 5, late.reload.day
  end

  test "two on one day only gets a warning" do
    @save.update!(season_length: 28)
    2.times { |n| add "Feast #{n}", "winter", 4 }
    get calendar_url
    assert_select "#winter td.holiday a", 2
    assert_select ".size-warning", /Winter, day 4 has more than one holiday/
    assert_select ".jump-bar a", 4
  end

  test "fall is called autumn if the player says so" do
    @save.update!(season_length: 7)
    users(:one).update!(say_autumn: true)
    get calendar_url
    assert_select "#fall h2", "Autumn"
  end

  test "can be hidden from the menu" do
    users(:one).update!(hidden_parts: %w[calendar])
    get root_url
    assert_select ".nav-link", text: "Calendar", count: 0
  end

  test "cannot see or change another player's holidays" do
    theirs = game_saves(:two).holidays.create!(name: "Secret day", season: "spring", day: 1)
    get holiday_url(theirs), headers: MODAL
    assert_response :not_found
    patch holiday_url(theirs), params: { holiday: { name: "Mine" } }
    assert_response :not_found
  end

  private

  def add(name, season, day, **details) = @save.holidays.create!(name: name, season: season, day: day, **details)
end
