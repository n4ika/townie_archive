# What else changes in a family when one relationship is added, changed or removed. Not a database table.
#
# It only looks at what follows from that one relationship. Relationships the player set are never touched:
# only the ones marked automatic can be changed or removed.
class FamilyChanges
  # action is :add, :change or :remove. relationship is the one already saved, for a change or removal.
  Change = Struct.new(:action, :link, :relationship) do
    def key = link.pair.join("-")
    def add? = action == :add
    def change? = action == :change
    def remove? = action == :remove
  end

  Row = Struct.new(:id, :sim_id, :other_id, :type, :automatic) do
    def to_a = [ sim_id, other_id, type ]
    def pair = [ sim_id, other_id ].sort
    def link = FamilyTree.link(*to_a)
  end

  # Before saving a new or changed relationship
  def self.saving(relationship) = new(relationship)

  def self.removing(relationship) = new(relationship, removing: true)

  attr_reader :list

  def initialize(relationship, removing: false)
    @relationship = relationship
    @removing = removing
    @list = family? ? find_changes : []
  end

  def any? = list.any?

  # Makes the changes that were ticked, or all of them when "ticked" is nil, and returns how many relationships were added.
  # Unticking a change or a removal keeps that relationship as it is, and it counts as set by the player from then on.
  def apply(ticked = nil)
    list.count do |change|
      if ticked && ticked.exclude?(change.key)
        change.relationship&.update!(automatic: false)
        next false
      end

      case change.action
      when :add then Relationship.new(details(change.link)).save
      when :change then change.relationship.update!(details(change.link)) && false
      when :remove then change.relationship.destroy! && false
      end
    end
  end

  # Everyone named in the list, for showing it: { id => Sim }
  def sims
    @sims ||= Sim.where(id: list.flat_map { |change| [ change.link.sim_id, change.link.other_id, change.link.through ] }.compact.uniq).index_by(&:id)
  end

  def types
    @types ||= RelationshipType.where(name: FamilyTree::TYPES).index_by(&:name)
  end

  private

  def family? = @relationship.relationship_type&.kind == "family"

  def details(link)
    { sim_id: link.sim_id, other_sim_id: link.other_id, relationship_type: types.fetch(link.type), automatic: true }
  end

  def find_changes
    original, others = saved_rows.partition { |row| row.id == @relationship.id }
    set_by_player = others.reject(&:automatic)

    before = FamilyTree.new((set_by_player + original.reject(&:automatic)).map(&:to_a)).links
    after = FamilyTree.new(set_by_player.map(&:to_a) + (@removing ? [] : [ this_one ])).links

    others_by_pair = others.index_by(&:pair)
    own_pair = [ @relationship.sim_id, @relationship.other_sim_id ].sort

    changes = after.except(own_pair).filter_map { |pair, link| added_or_changed(link, before[pair], others_by_pair[pair]) }
    changes += before.except(own_pair, *after.keys).filter_map do |pair, link|
      row = others_by_pair[pair]
      Change.new(:remove, row.link.tap { |kept| kept.through = link.through }, saved(row)) if row&.automatic
    end
    changes.reject { |change| !change.add? && change.relationship.nil? }
  end

  def added_or_changed(link, link_before, row)
    if row.nil?
      Change.new(:add, link) unless link_before
    elsif row.automatic && !link.same_as?(link_before) && !link.same_as?(row.link)
      Change.new(:change, link, saved(row))
    end
  end

  def this_one = [ @relationship.sim_id, @relationship.other_sim_id, @relationship.relationship_type.name ]

  def saved(row)
    @saved ||= {}
    @saved[row.id] ||= Relationship.find_by(id: row.id)
  end

  # Every family relationship in the save, as it is in the database
  def saved_rows
    Relationship.joins(:relationship_type).where(relationship_types: { kind: "family" })
                .where(sim_id: Sim.where(game_save_id: @relationship.sim.game_save_id).select(:id))
                .pluck(:id, :sim_id, :other_sim_id, "relationship_types.name", :automatic).map { |row| Row.new(*row) }
  end
end
