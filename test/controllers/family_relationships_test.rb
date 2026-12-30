require "test_helper"

class FamilyRelationshipsTest < ActionDispatch::IntegrationTest
  MODAL = { "Turbo-Frame" => "modal" }.freeze
  FAMILY = { "Turbo-Frame" => "family-changes" }.freeze

  setup do
    sign_in_as users(:one)
    @save = sims(:odessa).game_save
    @alice = sim("Alice", "She / her", "adult")
    @barbara = sim("Barbara", "She / her", "elder")
    @julia = sim("Julia", "She / her", "child")
    Relationship.create!(sim: @alice, other_sim: @barbara, relationship_type: type(:parent))
  end

  test "adding a daughter adds her grandmother too" do
    get family_sim_relationships_url(@alice, other_sim_id: @julia.id, relationship_type_id: type(:child).id), headers: FAMILY
    assert_response :success
    assert_select "turbo-frame#family-changes input[name='family[]'][value=?][checked]", key(@julia, @barbara), 1
    assert_select ".family-list strong", "Barbara is Julia's grandmother"
    assert_select ".family-list small", "Through Alice"

    assert_difference("Relationship.count", 2) { add(@alice, @julia, :child) }
    assert_equal "Julia is now Alice's daughter. 1 more relationship added in the family.", flash[:notice]
    assert_equal "Grandmother", between(@julia, @barbara).label_for(@julia)
    assert_predicate between(@julia, @barbara), :automatic?
    assert_not between(@alice, @julia).automatic?

    get sim_url(@julia)
    assert_select ".relationships .photo-note", "Grandmother"
  end

  test "unticked ones aren't added" do
    assert_difference("Relationship.count", 1) { add(@alice, @julia, :child, family_for: type(:child).id) }
    assert_nil between(@julia, @barbara)
  end

  test "a list for another label isn't used" do
    assert_difference("Relationship.count", 2) { add(@alice, @julia, :child, family_for: type(:sibling).id) }
  end

  test "nothing extra for friends" do
    get family_sim_relationships_url(@alice, other_sim_id: @julia.id, relationship_type_id: type(:friend).id), headers: FAMILY
    assert_select ".family-list", 0
    assert_difference("Relationship.count", 1) { add(@alice, @julia, :friend) }
  end

  test "relationships the player set are never changed" do
    Relationship.create!(sim: @julia, other_sim: @barbara, relationship_type: type(:aunt_or_uncle))
    assert_difference("Relationship.count", 1) { add(@alice, @julia, :child) }
    assert_equal "Aunt", between(@julia, @barbara).label_for(@julia)
  end

  test "siblings become half-siblings once their other parents are both known and different" do
    max, ben, carl = sim("Max", "He / him", "child"), sim("Ben", "He / him", "adult"), sim("Carl", "He / him", "adult")
    add(@alice, @julia, :child)
    add(@alice, max, :child)
    assert_equal "Sibling", between(@julia, max).relationship_type.name

    add(@julia, ben, :parent)
    assert_equal "Sibling", between(@julia, max).relationship_type.name
    assert_nil between(max, ben)

    get family_sim_relationships_url(max, other_sim_id: carl.id, relationship_type_id: type(:parent).id), headers: FAMILY
    assert_select ".family-list legend", "This also changes"
    add(max, carl, :parent)
    assert_equal "Half-sibling", between(@julia, max).relationship_type.name
  end

  test "removing one offers to remove what it added" do
    add(@alice, @julia, :child)
    mother = between(@alice, @barbara)

    get edit_sim_relationship_url(@alice, mother), headers: MODAL
    assert_select "a[href=?]", confirm_removal_sim_relationship_path(@alice, mother), "Remove relationship"
    get confirm_removal_sim_relationship_url(@alice, mother), headers: MODAL
    assert_select "dialog .family-list strong", "Barbara is Julia's grandmother"

    assert_difference("Relationship.count", -2) do
      patch sim_relationship_url(@alice, mother), params: { remove: "1", family_for: "removal", family: [ key(@julia, @barbara) ] }
    end
  end

  test "one that's kept counts as set by the player" do
    add(@alice, @julia, :child)
    assert_difference("Relationship.count", -1) do
      patch sim_relationship_url(@alice, between(@alice, @barbara)), params: { remove: "1", family_for: "removal" }
    end
    assert_not between(@julia, @barbara).automatic?
  end

  test "changing a worked-out one makes it the player's" do
    add(@alice, @julia, :child)
    patch sim_relationship_url(@julia, between(@julia, @barbara)), params: { relationship_type_id: type(:aunt_or_uncle).id }
    assert_not between(@julia, @barbara).automatic?
    assert_equal "Aunt", between(@julia, @barbara).label_for(@julia)
  end

  test "a big save only shows their household until you search" do
    @alice.update!(household: households(:willow_fen))
    9.times { |number| sim("Extra #{number}", nil, "adult") }

    get new_sim_relationship_url(@alice), headers: MODAL
    assert_select "input#sim-search"
    assert_select ".finder-list li", @save.sims.count - 1
    assert_select ".finder-list li:not([hidden])", households(:willow_fen).sims.where.not(id: @alice.id).count
    assert_select ".finder-heading", "In Alice's household"
  end

  private

  def sim(name, pronouns, age) = Sim.create!(game_save: @save, first_name: name, pronouns: pronouns, age: age)
  def type(name) = relationship_types(name)
  def key(*sims) = sims.map(&:id).sort.join("-")
  def between(one, two) = Relationship.between(one, two).first

  def add(viewer, other, label, **extra)
    post sim_relationships_url(viewer), params: { other_sim_id: other.id, relationship_type_id: type(label).id, **extra }
  end
end
