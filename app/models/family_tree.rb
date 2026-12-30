# Works out the rest of a family from the relationships a player has set. Not a database table.
#
# Each row is [ sim_id, other_id, "Parent" ], reading "other is sim's Parent", like a Relationship.
# links has one answer for each pair: grandparents, great-grandparents, siblings, aunts, uncles and cousins.
# Step-family and in-laws aren't worked out.
class FamilyTree
  # The closest relationship wins when a pair could have two
  TYPES = [ "Parent", "Sibling", "Half-sibling", "Grandparent", "Great-grandparent", "Aunt or uncle", "Cousin" ].freeze

  # The same relationship from the other side
  TURNED = { "Child" => "Parent", "Grandchild" => "Grandparent", "Great-grandchild" => "Great-grandparent",
             "Niece or nephew" => "Aunt or uncle" }.freeze
  EVEN = [ "Sibling", "Half-sibling", "Cousin" ].freeze # the same from both sides

  # "through" is the Sim who connects the two, such as the mother between a girl and her grandmother
  Link = Struct.new(:sim_id, :other_id, :type, :through) do
    def pair = [ sim_id, other_id ].sort
    def same_as?(link) = link && [ sim_id, other_id, type ] == [ link.sim_id, link.other_id, link.type ]
  end

  # Writes a relationship one way round, so two of them can be compared
  def self.link(sim_id, other_id, type, through = nil)
    if TURNED.key?(type)
      Link.new(other_id, sim_id, TURNED[type], through)
    elsif EVEN.include?(type)
      Link.new(*[ sim_id, other_id ].sort, type, through)
    else
      Link.new(sim_id, other_id, type, through)
    end
  end

  def initialize(rows)
    @known = TYPES.to_h { |type| [ type, {} ] }

    rows.each do |sim_id, other_id, type|
      link = FamilyTree.link(sim_id, other_id, type)
      next unless @known.key?(link.type)

      know(link.type, link.sim_id, link.other_id)
      know(link.type, link.other_id, link.sim_id) if EVEN.include?(link.type)
    end
  end

  # { [ 4, 9 ] => Link }, with the lower ID first in each pair
  def links
    @links ||= begin
      people = @known.values.flat_map { |list| list.flat_map { |id, others| [ id, *others ] } }.uniq
      answers = people.to_h { |id| [ id, family_of(id) ] }

      TYPES.each_with_object({}) do |type, found|
        answers.each do |id, family|
          family[type].each do |other_id, through|
            next if other_id == id

            link = FamilyTree.link(id, other_id, type, through)
            found[link.pair] ||= link
          end
        end
      end
    end
  end

  private

  def know(type, id, other_id)
    (@known[type][id] ||= []) << other_id
  end

  def known(type, id) = @known[type].fetch(id, [])

  # Everyone found for one Sim, as { type => { other_id => through } }
  def family_of(id)
    full, half = siblings(id).partition { |_, (type, _)| type == "Sibling" }.map { |list| list.to_h { |other, (_, through)| [ other, through ] } }

    { "Parent" => parents[id] || {}, "Sibling" => full, "Half-sibling" => half, "Grandparent" => grandparents(id),
      "Great-grandparent" => great_grandparents(id), "Aunt or uncle" => aunts_and_uncles(id), "Cousin" => cousins(id) }
  end

  # Everyone's parents. Sims the player made full siblings have the same ones, as long as that's no more than two.
  def parents
    @parents ||= begin
      own = @known["Parent"].transform_values { |ids| ids.to_h { |id| [ id, nil ] } }
      shared = own.transform_values(&:dup)

      @known["Sibling"].each_key do |id|
        group = sibling_group(id)
        everyone = group.flat_map { |each| own.fetch(each, {}).keys }.uniq
        next if everyone.size > 2

        everyone.each do |parent|
          (shared[id] ||= {})[parent] ||= group.find { |each| own.fetch(each, {}).key?(parent) } unless own.fetch(id, {}).key?(parent)
        end
      end
      shared
    end
  end

  def children
    @children ||= parents.each_with_object({}) { |(id, list), found| list.each_key { |parent| (found[parent] ||= []) << id } }
  end

  # The Sim, their siblings, and their siblings' siblings, from what the player set
  def sibling_group(id)
    group = [ id ]
    group.each { |each| known("Sibling", each).each { |other| group << other unless group.include?(other) } }
    group
  end

  # { other_id => [ type, through ] }. Sims who share a parent are siblings, or half-siblings
  # when each of them also has a parent the other doesn't.
  def siblings(id)
    @siblings ||= {}
    @siblings[id] ||= begin
      found = {}
      known("Sibling", id).each { |other| found[other] = [ "Sibling", nil ] }
      known("Half-sibling", id).each { |other| found[other] ||= [ "Half-sibling", nil ] }
      sibling_group(id).each { |other| found[other] ||= [ "Sibling", known("Sibling", id).first ] unless other == id }

      mine = parents.fetch(id, {}).keys
      mine.each do |parent|
        children.fetch(parent, []).each do |other|
          next if other == id || found.key?(other)

          theirs = parents[other].keys
          half = (mine & theirs).size < 2 && (mine - theirs).any? && (theirs - mine).any?
          found[other] = [ half ? "Half-sibling" : "Sibling", parent ]
        end
      end
      found
    end
  end

  def grandparents(id)
    @grandparents ||= {}
    @grandparents[id] ||= begin
      found = known("Grandparent", id).to_h { |other| [ other, nil ] }
      parents.fetch(id, {}).each_key { |parent| parents.fetch(parent, {}).each_key { |other| found[other] ||= parent } }
      found
    end
  end

  def great_grandparents(id)
    found = known("Great-grandparent", id).to_h { |other| [ other, nil ] }
    parents.fetch(id, {}).each_key { |parent| grandparents(parent).each_key { |other| found[other] ||= parent } }
    grandparents(id).each_key { |grandparent| parents.fetch(grandparent, {}).each_key { |other| found[other] ||= grandparent } }
    found
  end

  def aunts_and_uncles(id)
    @aunts_and_uncles ||= {}
    @aunts_and_uncles[id] ||= begin
      found = known("Aunt or uncle", id).to_h { |other| [ other, nil ] }
      parents.fetch(id, {}).each_key { |parent| siblings(parent).each_key { |other| found[other] ||= parent } }
      found
    end
  end

  def cousins(id)
    found = known("Cousin", id).to_h { |other| [ other, nil ] }
    aunts_and_uncles(id).each_key { |aunt| children.fetch(aunt, []).each { |other| found[other] ||= aunt } }
    found
  end
end
