require "test_helper"

class TodosTest < ActionDispatch::IntegrationTest
  MODAL = { "Turbo-Frame" => "modal" }.freeze

  setup do
    sign_in_as users(:one)
    @save = game_saves(:one)
    @odessa = sims(:odessa)
    @fen = households(:willow_fen)
    @lot = save_lots(:crick_cabana)
    @world = worlds(:willow_creek)
  end

  test "the page starts empty, and adds one with a word and a kind" do
    get todos_url
    assert_select ".empty-state strong", "Nothing to do yet!"
    assert_select ".tab-picker", 0
    assert_select ".nav-link[aria-current=page]", "To-do"

    post todos_url, params: { todo: { body: "  Throw   Harvestfest ", kind: "play" } }
    assert_redirected_to todos_url
    follow_redirect!
    assert_select ".todo label", "Throw Harvestfest"
    assert_select ".todo small", "Whole save"
    assert_select ".quick-add input[autofocus]", 1
    assert_select "#todos-left", "1 left"

    post todos_url, params: { todo: { body: " ", kind: "play" } }
    assert_response :unprocessable_content
    assert_select ".form-errors li", 1
  end

  test "tabs show one kind, and adding keeps you there" do
    %w[play prep idea other].each { |kind| add "A #{kind}", kind: kind }
    get todos_url(kind: "idea")
    assert_select ".todo", 1
    assert_select ".tab-picker a[aria-current]", "Ideas (1)"
    assert_select "select[name='todo[kind]'] option[selected][value=idea]", 1

    post todos_url, params: { tab: "idea", todo: { body: "Another", kind: "idea" } }
    assert_redirected_to todos_url(kind: "idea")
    post todos_url, params: { tab: "idea", todo: { body: "To play", kind: "play" } }
    assert_redirected_to todos_url
  end

  test "checking one off changes its row and the counts, and it can be undone" do
    todo = add "Max Logic", about_key: "sim-#{@odessa.id}"
    patch check_todo_url(todo), params: { todo: { done: "1" }, on: "sim-#{@odessa.id}" }, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_match %(<turbo-stream action="replace" target="todo_#{todo.id}">), response.body
    assert_match "done!", response.body
    assert_no_match "Odessa Hartwell", response.body # the page is already about her
    assert_match %(target="todos-all"><template>0</template>), response.body
    assert todo.reload.done

    get todos_url
    assert_select ".todo-done label", "Max Logic"
    assert_select ".empty-state strong", "All done!"

    patch check_todo_url(todo), params: { todo: { done: "0" } }
    assert_not todo.reload.done
  end

  test "finished ones are cut to five, and can be cleared" do
    6.times { |n| add "Done #{n}", done: true }
    keep = add "Still to do"
    get todos_url
    assert_select ".todo-done", 5
    assert_select "a", "Show all 6 done"
    get todos_url(done: "all")
    assert_select ".todo-done", 6

    delete done_todos_url
    assert_equal [ keep ], @save.todos.to_a
  end

  test "each page has a button, then a card once there's something to do" do
    { sim_url(@odessa) => "sim-#{@odessa.id}", household_url(@fen) => "household-#{@fen.id}", save_lot_url(@lot) => "lot-#{@lot.id}",
      world_url(@world) => "world-#{@world.id}", save_lot_url(save_lots(:studio)) => "lot-#{save_lots(:studio).id}" }.each do |address, key|
      get address
      assert_select ".record-actions a[data-turbo-frame=modal]", { text: "Add to-do", count: 1 }, address
      assert_select ".todo", 0

      get new_todo_url(about: key), headers: MODAL
      assert_select "dialog select[name='todo[about_key]'] option[selected][value='#{key}']", 1

      post todos_url, params: { save: @save.id, todo: { body: "About #{key}", kind: "prep", about_key: key } }, headers: MODAL.merge("Referer" => address)
      assert_redirected_to address
      get address
      assert_select ".record-actions a", { text: "Add to-do", count: 0 }, address
      assert_select ".todo label", "About #{key}"
      Todo.delete_all # so the next page starts empty too
    end
  end

  test "a household's page has its Sims' to-dos, and a world's page has its lots'" do
    add "For Odessa", about_key: "sim-#{@odessa.id}"
    add "For the cabana", about_key: "lot-#{@lot.id}"
    get household_url(@fen)
    assert_select ".todo", 1
    assert_select ".todo small a", "Odessa Hartwell"
    get world_url(@world)
    assert_select ".todo", 1
    assert_select ".todo small a", "Crick Cabana"
    get sim_url(@odessa)
    assert_select ".todo small", 0
  end

  test "edits, moves to the whole save, and deletes" do
    todo = add "Fix the roof", about_key: "lot-#{@lot.id}"
    get edit_todo_url(todo), headers: MODAL
    assert_select "dialog input[value='Fix the roof']", 1

    patch todo_url(todo), params: { todo: { body: "Paint the roof", kind: "idea", about_key: "" } }
    assert_equal [ "Paint the roof", "idea", nil ], todo.reload.then { |saved| [ saved.body, saved.kind, saved.about ] }
    assert_difference("Todo.count", -1) { delete todo_url(todo) }
  end

  test "deleting a Sim keeps the to-do" do
    todo = add "Max Logic", about_key: "sim-#{@odessa.id}"
    @odessa.destroy!
    assert_nil todo.reload.about
  end

  test "the dashboard has what to sort out first, then to-dos without ideas" do
    4.times { |n| add "Play #{n}" }
    add "Someday", kind: "idea"
    get root_url
    assert_select "#to-do li.sort-out", 2
    assert_select "#to-do li.sort-out button", "Ignore"
    assert_select "#to-do .todo", 3
    assert_select "#to-do .todo label", text: "Someday", count: 0
    assert_select ".dashboard-jumps a[href='#to-do']", 0

    get todos_url
    assert_select "li.sort-out", 2
  end

  test "the dashboard has no card when there's nothing to do" do
    sims(:mira).update!(household: @fen)
    mods(:clutter).update!(installed: true)
    get root_url
    assert_select "#to-do", 0
  end

  test "the menu and the dashboard can be hidden apart" do
    add "Max Logic", about_key: "sim-#{@odessa.id}"
    users(:one).update!(hidden_parts: %w[to-do])
    get root_url
    assert_select "#to-do", 0
    assert_select ".nav-link", "To-do"

    users(:one).update!(hidden_parts: %w[todo-menu])
    get root_url
    assert_select "#to-do .todo", 1
    assert_select ".nav-link", text: "To-do", count: 0
    get sim_url(@odessa)
    assert_select ".todo", 0
    get household_url(households(:vatore))
    assert_select "a", text: "Add to-do", count: 0
    get todos_url
    assert_select ".todo", 1
  end

  test "cannot see or change another player's, or be about their things" do
    theirs = game_saves(:two).todos.create!(body: "Secret")
    get todos_url
    assert_select ".todo", 0
    patch todo_url(theirs), params: { todo: { body: "Mine" } }
    assert_response :not_found
    patch check_todo_url(theirs), params: { todo: { done: "1" } }
    assert_response :not_found

    assert_no_difference "Todo.count" do
      post todos_url, params: { todo: { body: "Spy", kind: "play", about_key: "sim-#{sims(:other_player).id}" } }
    end
    assert_response :unprocessable_content

    post todos_url, params: { save: game_saves(:two).id, todo: { body: "Lands in my save", kind: "play" } }
    assert_equal @save, Todo.last.game_save
  end

  private

  def add(body, **details) = @save.todos.create!(body: body, **details)
end
