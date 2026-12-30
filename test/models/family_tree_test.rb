require "test_helper"

class FamilyTreeTest < ActiveSupport::TestCase
  ALICE, BARBARA, JULIA, THEO, MAX, BEN, CARL = *1..7

  test "a parent's parent is a grandparent" do
    assert_family [ [ ALICE, BARBARA, "Parent" ], [ ALICE, JULIA, "Child" ] ], JULIA, "Grandparent", BARBARA
  end

  test "aunts, uncles, cousins and great-grandparents" do
    rows = [ [ ALICE, BARBARA, "Parent" ], [ ALICE, JULIA, "Child" ], [ ALICE, THEO, "Sibling" ], [ THEO, MAX, "Child" ], [ BARBARA, CARL, "Parent" ] ]
    assert_family rows, JULIA, "Aunt or uncle", THEO
    assert_family rows, JULIA, "Cousin", MAX
    assert_family rows, JULIA, "Great-grandparent", CARL
    assert_family rows, THEO, "Parent", BARBARA
  end

  test "half-siblings only when their other parents are both known and different" do
    rows = [ [ JULIA, ALICE, "Parent" ], [ MAX, ALICE, "Parent" ] ]
    assert_family rows, JULIA, "Sibling", MAX
    assert_family rows + [ [ JULIA, BEN, "Parent" ] ], JULIA, "Sibling", MAX
    assert_family rows + [ [ JULIA, BEN, "Parent" ], [ MAX, BEN, "Parent" ] ], JULIA, "Sibling", MAX
    assert_family rows + [ [ JULIA, BEN, "Parent" ], [ MAX, CARL, "Parent" ] ], JULIA, "Half-sibling", MAX
  end

  test "a parent isn't guessed for siblings it only worked out" do
    links = FamilyTree.new([ [ JULIA, ALICE, "Parent" ], [ MAX, ALICE, "Parent" ], [ JULIA, BEN, "Parent" ] ]).links
    assert_nil links[[ MAX, BEN ].sort]
  end

  test "step-family and loops are left alone" do
    assert_equal 1, FamilyTree.new([ [ ALICE, BARBARA, "Step-parent" ], [ ALICE, JULIA, "Child" ] ]).links.size
    assert_equal 3, FamilyTree.new([ [ ALICE, BARBARA, "Parent" ], [ BARBARA, JULIA, "Parent" ], [ JULIA, ALICE, "Parent" ] ]).links.size
  end

  private

  def assert_family(rows, sim, type, other)
    link = FamilyTree.new(rows).links[[ sim, other ].sort]
    assert link, "Nothing found between #{sim} and #{other}"
    assert link.same_as?(FamilyTree.link(sim, other, type)), "Found #{link.type} instead of #{type}"
  end
end
