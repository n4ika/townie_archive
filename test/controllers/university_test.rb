require "test_helper"

class UniversityTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @odessa = sims(:odessa) # an elder
  end

  test "an enrolled Sim has a school and degree, and distinguished only where the school specializes" do
    patch sim_url(@odessa), params: { sim: { university_status: "enrolled", university: "foxbury", degree_id: degrees(:physics).id, distinguished: "1" } }
    @odessa.reload
    assert_equal [ "enrolled", "foxbury", degrees(:physics), true ], [ @odessa.university_status, @odessa.university, @odessa.degree, @odessa.distinguished ]

    follow_redirect!
    assert_select "h2", "University"
    assert_select ".facts div", /School\s*Foxbury Institute/
    assert_select ".facts div", /Degree\s*Physics\s+Distinguished/

    @odessa.update!(university: "britechester")
    assert_not @odessa.distinguished, "Physics isn't distinguished at Britechester"
  end

  test "not enrolled clears the school and degree" do
    @odessa.update!(university_status: "enrolled", university: "britechester", degree: degrees(:drama), distinguished: true)
    assert @odessa.distinguished
    @odessa.update!(university_status: "not_enrolled")
    assert_equal [ nil, nil, false ], [ @odessa.university, @odessa.degree, @odessa.distinguished ]
    assert_empty @odessa.earned_degrees
  end

  test "graduating adds the degree to the list, and they can go back for another" do
    @odessa.update!(university_status: "enrolled", university: "foxbury", degree: degrees(:physics))
    patch sim_section_url(@odessa, "university"), params: { sim: { university_status: "graduated", university: "foxbury", degree_id: degrees(:physics).id, distinguished: "1", honors: "1" } }
    @odessa.reload
    assert_equal [ "graduated", nil, nil, false ], [ @odessa.university_status, @odessa.university, @odessa.degree, @odessa.honors ]
    assert_equal [ [ "Physics", "Foxbury Institute", true, true ] ], @odessa.earned_degrees.map { |earned| [ earned.name, earned.university_name, earned.distinguished, earned.honors ] }

    @odessa.update!(university_status: "enrolled", university: "britechester", degree: degrees(:drama))
    get sim_url(@odessa)
    assert_select ".university-card .facts div", /Degree\s*Drama/
    assert_select ".university-card h3", "Degrees earned"
    assert_select ".degree-list li", /Physics\s*Foxbury Institute\s*Distinguished\s*Honors/

    get root_url
    assert_select ".bar-list li", /Physics\s*1/
    assert_select ".bar-list li", /Drama\s*1/

    @odessa.update!(university_status: "graduated")
    assert_equal %w[Physics Drama], @odessa.earned_degrees.reload.map(&:name)
    get sims_url, params: { university: "foxbury" }
    assert_select "tbody tr", 1
  end

  test "degrees are added, changed and removed from the card" do
    modal = { "Turbo-Frame" => "modal" }
    @odessa.update!(university_status: "graduated")
    get new_sim_earned_degree_url(@odessa), headers: modal
    assert_select "dialog select[name='earned_degree[degree_id]']"

    assert_no_difference("EarnedDegree.count") { post sim_earned_degrees_url(@odessa), params: { earned_degree: { university: "", degree_id: "" } } }
    assert_response :unprocessable_content
    post sim_earned_degrees_url(@odessa), params: { earned_degree: { university: "britechester", degree_id: degrees(:physics).id, distinguished: "1", honors: "1" } }
    earned = @odessa.earned_degrees.sole
    assert_equal [ false, true ], [ earned.distinguished, earned.honors ], "Physics isn't distinguished at Britechester"

    get edit_sim_earned_degree_url(@odessa, earned), headers: modal
    assert_select "dialog button", "Remove degree"
    patch sim_earned_degree_url(@odessa, earned), params: { earned_degree: { university: "foxbury", distinguished: "1" } }
    assert earned.reload.distinguished

    # Someone with a degree can't be Not enrolled
    get edit_sim_section_url(@odessa, "university"), headers: modal
    assert_select "select[name='sim[university_status]'] option", 2
    @odessa.reload.update!(university_status: "not_enrolled")
    assert @odessa.university_graduated?

    delete sim_earned_degree_url(@odessa, earned)
    assert_empty @odessa.earned_degrees.reload
  end

  test "another player's Sim can't be given a degree" do
    sign_in_as users(:two)
    post sim_earned_degrees_url(@odessa), params: { earned_degree: { university: "foxbury" } }
    assert_response :not_found
    assert_empty @odessa.earned_degrees
  end

  test "degrees come back from an export, and are in a copy of the save" do
    @odessa.update!(university_status: "graduated", university: "foxbury", degree: degrees(:physics), distinguished: true)
    @odessa.update!(university_status: "enrolled", university: "britechester", degree: degrees(:drama))
    save = users(:one).game_saves.create!(name: "Fresh save")
    users(:one).update!(current_game_save: save)
    tabs = SaveExport.new(game_saves(:one)).tabs
    assert_equal [ "Odessa Hartwell", "Foxbury Institute", "Physics", "Yes", "No" ], tabs["Degrees"].last
    Import.start(users(:one), "backup.xlsx", tabs.transform_values { |rows| rows.each.with_index(1).map { |row, number| [ number, row.map { |cell| cell&.to_s } ] } }).plan.save!

    copy = SaveCopy.new(game_saves(:one))
    assert copy.save
    [ save, copy.game_save ].each do |game_save|
      odessa = game_save.sims.find_by!(first_name: "Odessa")
      assert_equal [ "enrolled", degrees(:drama) ], [ odessa.university_status, odessa.degree ]
      assert_equal [ [ "Physics", true ] ], odessa.earned_degrees.map { |earned| [ earned.name, earned.distinguished ] }
    end
  end

  test "honors only after graduating, and a university activity only while enrolled" do
    soccer = Career.create!(name: "Soccer Team Player", kind: "University activity", pack: "Discover University", ages: %w[young_adult adult elder])
    @odessa.update!(university_status: "enrolled", school_activity: soccer, honors: true)
    assert_not @odessa.honors
    assert_equal soccer, @odessa.school_activity

    get sim_url(@odessa)
    assert_select ".facts div", /Activity\s*Soccer Team Player/

    @odessa.update!(university_status: "graduated", honors: true)
    assert @odessa.honors
    assert_nil @odessa.school_activity, "only students have a university activity"

    get sim_url(@odessa)
    assert_select ".facts dt", text: "Activity", count: 0
  end

  test "a Sim younger than a young adult isn't at university" do
    mira = sims(:mira) # a teen
    mira.update!(university_status: "enrolled", university: "foxbury")
    assert_equal [ "not_enrolled", nil ], [ mira.university_status, mira.university ]

    get sim_url(mira)
    assert_select "h2", text: "University", count: 0
    assert_select ".facts dt", "After-school activity"
  end

  test "the form has the university fields, the list filters by them, and the dashboard counts students" do
    get edit_sim_section_url(@odessa, "university"), headers: { "Turbo-Frame" => "modal" }
    assert_select "select[name='sim[university_status]'] option", 3
    assert_select "select[name='sim[degree_id]'] option[value='#{degrees(:physics).id}'][data-distinguished-at='foxbury']"
    assert_select "input[type=checkbox][name='sim[honors]']"
    assert_select "select[name='sim[school_activity_id]']", 1 # the university activity; the after-school one is with the career

    @odessa.update!(university_status: "enrolled", university: "foxbury", degree: degrees(:physics))
    get sims_url, params: { university: "foxbury" }
    assert_select "tbody tr", 1
    get sims_url, params: { university: "graduated" }
    assert_select "tbody tr td", text: /Odessa/, count: 0

    get root_url
    assert_select ".bar-list li", /Physics\s*1/
  end

  test "university columns go out in an export and come back in an import" do
    @odessa.update!(university_status: "enrolled", university: "britechester", degree: degrees(:drama), distinguished: true)
    rows = SaveExport.new(game_saves(:one)).send(:sim_rows)
    row = rows.find { |cells| cells.first == "Odessa" }
    assert_equal [ "Enrolled", "University of Britechester", "Drama", "Yes", "No" ], %w[University School Degree Distinguished Honors].map { |heading| row[rows.first.index(heading)] }

    user = users(:one)
    save = user.game_saves.create!(name: "Fresh save")
    user.update!(current_game_save: save)
    sheet = [ [ "First name", "Age", "University", "School", "Degree", "Distinguished" ], [ "Pip", "Young adult", "Enrolled", "Foxbury Institute", "physics", "yes" ],
              [ "Juno", "Adult", "Graduated", "Foxbury Institute", "physics", "yes" ] ]
    Import.start(user, "tracker.xlsx", { "Sims" => sheet.each.with_index(1).map { |cells, number| [ number, cells ] } }).plan.save!
    pip = save.sims.find_by!(first_name: "Pip")
    assert_equal [ "enrolled", "foxbury", degrees(:physics), true ], [ pip.university_status, pip.university, pip.degree, pip.distinguished ]
    juno = save.sims.find_by!(first_name: "Juno")
    assert_equal [ "graduated", nil ], [ juno.university_status, juno.degree ]
    assert_equal [ [ "Physics", "foxbury", true ] ], juno.earned_degrees.map { |earned| [ earned.name, earned.university, earned.distinguished ] }
  end
end
