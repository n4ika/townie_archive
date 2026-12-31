require "test_helper"

class DucksTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @save, @odessa = game_saves(:one), sims(:odessa)
  end

  test "a duck waits out of sight on every page, for visitors too" do
    get root_url
    assert_select "[data-controller=duck][data-turbo-temporary] .duck-visitor[hidden][aria-hidden=true] .duck-button[tabindex='-1']", 1
    assert_select ".duck-parade[hidden] .duck-marcher", 7
    assert_select ".duck[data-goodbyes]", 1
    assert_equal DucksHelper::GOODBYE_LINES, JSON.parse(css_select(".duck-visitor").first["data-goodbyes"])
    assert_select "[data-duck-collect-url-value='#{collected_ducks_path}']", 1

    sign_out
    get help_url
    assert_select "[data-controller=duck]", 1
    assert_select "[data-duck-collect-url-value], #duck-counter", 0
  end

  test "collected ducks are counted on the account, and the counter waits for the first one" do
    get root_url
    assert_select "#duck-counter[hidden][data-count='0']", 1

    post collected_ducks_url
    assert_response :no_content
    get root_url
    assert_select "#duck-counter:not([hidden])", /1\s*duck collected/
    assert_select "#duck-counter + .site-buttons", 1

    11.times { post collected_ducks_url }
    get households_url
    assert_select "#duck-counter .counter", "000012"
    assert_select "#duck-counter [data-words]", "ducks collected"
    assert_equal 0, users(:two).ducks_collected

    sign_out
    assert_no_difference(-> { User.sum(:ducks_collected) }) { post collected_ducks_url }
  end

  test "one is in the graveyard once someone is" do
    get graveyard_url
    assert_select ".duck-graveyard", 0

    Death.for(@odessa, cause: "Old age").record!
    get graveyard_url
    assert_select ".graveyard .duck-graveyard .duck-bubble", "a respectful quack."
  end

  test "one turns up when the last to-do is done, and leaves when there's more to do" do
    get todos_url
    assert_select "#all-done-duck .duck", 0

    first, last = %w[One Two].map { |body| @save.todos.create!(body: body) }
    assert_no_match "duck-standing", check(first, "1")
    assert_match "duck-standing", check(last, "1")
    get todos_url
    assert_select "#all-done-duck .duck-bubble", "quack! nothing left to do."

    assert_no_match "duck-standing", check(last, "0")
    get todos_url
    assert_select "#all-done-duck .duck", 0
  end

  test "players can turn them off" do
    Death.for(@odessa, cause: "Old age").record!
    todo = @save.todos.create!(body: "One")
    users(:one).hide_part("ducks")

    assert_no_match "duck-standing", check(todo, "1")
    [ root_url, graveyard_url, todos_url ].each do |page|
      get page
      assert_select ".duck, [data-controller=duck], #duck-counter", 0
    end
  end

  private

  def check(todo, done)
    patch check_todo_url(todo), params: { todo: { done: done } }, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    response.body
  end
end
