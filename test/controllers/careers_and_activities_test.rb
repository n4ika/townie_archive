require "test_helper"

class CareersAndActivitiesTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @mira = sims(:mira) # a teen
  end

  test "careers and activities know who can take them" do
    assert careers(:barista).fits?("teen")
    assert_not careers(:education).fits?("teen")
    assert_equal "teens and older", careers(:barista).ages_label
    assert_equal "young adults and older", careers(:education).ages_label
    assert_equal "children and teens", careers(:drama_club).ages_label
    assert_equal "teens only", careers(:chess_team).ages_label
    assert_equal careers(:drama_club, :chess_team).sort, Career.activities.sort
    assert_not_includes Career.jobs, careers(:drama_club)
  end

  test "a teen can have a part-time job and an activity together" do
    patch sim_url(@mira), params: { sim: { career_id: careers(:barista).id, school_activity_id: careers(:chess_team).id } }
    @mira.reload
    assert_equal [ careers(:barista), careers(:chess_team) ], [ @mira.career, @mira.school_activity ]
    assert_empty @mira.misfits

    follow_redirect!
    assert_select ".facts div", /After-school activity\s*Chess Team Member/
    assert_select ".size-warning", text: /doesn't allow/, count: 0
  end

  test "young adults and older can have a second job" do
    odessa = sims(:odessa) # an elder
    retail = Career.create!(name: "Retail Employee", kind: "Part-time", pack: "Base Game", ages: %w[teen young_adult adult elder])
    patch sim_section_url(odessa, "basics"), params: { sim: { career_id: careers(:barista).id, second_career_id: retail.id } }
    assert_equal [ careers(:barista), retail ], odessa.reload.careers
    get sim_url(odessa)
    assert_select ".facts div", /Second job\s*Retail Employee/
    assert_select ".size-warning", text: /two jobs/, count: 0

    [ { career: retail.id }, { career: careers(:barista).id } ].each do |filter|
      get sims_url, params: filter
      assert_select "tbody tr", /Odessa.*Barista, Retail Employee/m
    end
    get root_url
    assert_select ".bar-list li", /Barista\s*1/
    assert_select ".bar-list li", /Retail Employee\s*1/

    odessa.update!(career: nil)
    assert_equal [ retail, nil ], [ odessa.career, odessa.second_career ], "the second job takes the first one's place"
    odessa.update!(second_career: retail)
    assert_nil odessa.second_career, "never the same job twice"
    @mira.update!(career: careers(:barista), second_career: retail)
    assert_nil @mira.second_career, "teens only have one"
    assert_not odessa.update(second_career: careers(:drama_club))
  end

  test "two jobs the game wouldn't allow get a reminder, and dismissing it covers every Sim" do
    odessa = sims(:odessa)
    odessa.update!(career: careers(:education), second_career: careers(:barista))
    get sim_url(odessa)
    warning = css_select(".dismissible").find { |box| box.text.include?("two jobs") }
    post dismissed_warnings_url, params: warning.css("input[type=hidden]").to_h { |input| [ input["name"], input["value"] ] }.slice("key", "situation")

    other = game_saves(:one).sims.create!(first_name: "Juno", age: "adult", career: careers(:education), second_career: careers(:barista))
    [ odessa, other ].each do |sim|
      get sim_url(sim)
      assert_select ".size-warning", text: /two jobs/, count: 0
    end
  end

  test "a second job comes in from a spreadsheet and goes out in an export" do
    save = users(:one).game_saves.create!(name: "Fresh save")
    users(:one).update!(current_game_save: save)
    rows = [ [ "First name", "Career", "Second job" ], [ "Pip", "Education", "Barista" ] ]
    Import.start(users(:one), "tracker.xlsx", { "Sims" => rows.each.with_index(1).map { |cells, number| [ number, cells ] } }).plan.save!
    assert_equal [ careers(:education), careers(:barista) ], save.sims.sole.careers

    sims = SaveExport.new(save).send(:sim_rows)
    assert_equal "Barista", sims.last[sims.first.index("Second job")]
  end

  test "an activity can't be a career, or the other way round" do
    assert_not @mira.update(career: careers(:drama_club))
    assert_not @mira.reload.update(school_activity: careers(:barista))
  end

  test "something that doesn't fit the age still saves, with a warning that can be dismissed" do
    @mira.update!(age: "child", career: careers(:barista))
    get sim_url(@mira)
    assert_select ".size-warning", /Mira is a child, but Barista is for teens and older/

    warning = css_select(".dismissible").find { |box| box.text.include?("Barista") }
    post dismissed_warnings_url, params: warning.css("input[type=hidden]").to_h { |input| [ input["name"], input["value"] ] }.slice("key", "situation")
    get sim_url(@mira)
    assert_select ".size-warning", text: /Barista/, count: 0
  end

  test "the form says which ages can take each choice, and lists activities on their own" do
    get edit_sim_section_url(@mira, "basics"), headers: { "Turbo-Frame" => "modal" }
    assert_select "select[name='sim[career_id]'] option[value='#{careers(:barista).id}'][data-ages='teen young_adult adult elder']"
    assert_select "select[name='sim[career_id]'] option[value='#{careers(:drama_club).id}']", 0
    assert_select "select[name='sim[school_activity_id]'] option[value='#{careers(:drama_club).id}'][data-ages='child teen']"
  end

  test "the Sims list filters by activity" do
    @mira.update!(school_activity: careers(:chess_team))
    get sims_url, params: { activity: careers(:chess_team).id }
    assert_select "tbody tr", 1
    get sims_url, params: { activity: "none" }
    assert_select "tbody tr td", text: /Mira/, count: 0
  end

  test "an activity in the Career column of a spreadsheet is imported as an activity, and exported in its own column" do
    user = users(:one)
    save = user.game_saves.create!(name: "Fresh save")
    user.update!(current_game_save: save)
    rows = [ [ "First name", "Age", "Career" ], [ "Pip", "Child", "Drama Club" ] ]
    Import.start(user, "tracker.xlsx", { "Sims" => rows.each.with_index(1).map { |cells, number| [ number, cells ] } }).plan.save!
    pip = save.sims.find_by!(first_name: "Pip")
    assert_equal [ nil, careers(:drama_club) ], [ pip.career, pip.school_activity ]

    sims = SaveExport.new(save).send(:sim_rows)
    assert_equal "Drama Club", sims.find { |row| row.first == "Pip" }[sims.first.index("School activity")]
  end
end
