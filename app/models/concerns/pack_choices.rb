# The packs and worlds a player plays with, for their whole account.
# What's turned off leaves the menus and lists, but anything a save already uses stays.
module PackChoices
  extend ActiveSupport::Concern

  # Only the packs that add something here, in the order they came out
  PACKS = {
    "Expansion packs" => [ "Get to Work", "Get Together", "City Living", "Cats & Dogs", "Seasons", "Get Famous", "Island Living", "Discover University",
                           "Eco Lifestyle", "Snowy Escape", "Cottage Living", "High School Years", "Growing Together", "Horse Ranch", "For Rent", "Lovestruck",
                           "Life & Death", "Businesses & Hobbies", "Enchanted by Nature", "Adventure Awaits", "Royalty & Legacy" ],
    "Game packs" => [ "Outdoor Retreat", "Spa Day", "Dine Out", "Vampires", "Parenthood", "Jungle Adventure", "StrangerVille", "Realm of Magic",
                      "Journey to Batuu", "Dream Home Decorator", "My Wedding Stories", "Werewolves" ],
    "Stuff packs and kits" => [ "Romantic Garden Stuff", "Movie Hangout Stuff", "Backyard Stuff", "Kids Room Stuff", "Bowling Night Stuff", "My First Pet Stuff",
                                "Moschino Stuff", "Tiny Living Stuff", "Nifty Knitting Stuff", "Paranormal Stuff", "Home Chef Hustle Stuff",
                                "Crystal Creations Stuff", "Bust the Dust Kit" ]
  }.freeze
  ALL_PACKS = PACKS.values.flatten.freeze

  # These lists aren't in the database, so their packs are here. The rest came with the game.
  LIFE_STATE_PACKS = { "Alien" => "Get to Work", "Fairy" => "Enchanted by Nature", "Imaginary Friend" => "Adventure Awaits", "Mermaid" => "Island Living",
                       "Servo" => "Discover University", "Skeleton" => "Jungle Adventure", "Spellcaster" => "Realm of Magic", "Vampire" => "Vampires",
                       "Werewolf" => "Werewolves" }.freeze
  SPECIES_PACKS = { "dog" => "Cats & Dogs", "cat" => "Cats & Dogs", "horse" => "Horse Ranch" }.freeze
  UNIVERSITY_PACK = "Discover University"

  # Whole parts of the website that hide with their pack, even if there's something in them. Nothing is deleted.
  PACK_PAGES = { "Get Together" => "Clubs", "Royalty & Legacy" => "Dynasties" }.freeze

  def pack_on?(pack) = pack.nil? || packs_off.exclude?(pack)
  def clubs? = pack_on?("Get Together")
  def dynasties? = pack_on?("Royalty & Legacy")
  def packs_on = ALL_PACKS - packs_off

  def packs_on=(names)
    self.packs_off = ALL_PACKS - Array(names)
  end

  def chosen_world_ids=(ids)
    self.hidden_world_ids = World.ids - Array(ids).map(&:to_i)
  end

  # Life states or species from the packs they have. keep is the one that's already chosen.
  def life_states_in(names, keep: nil) = names.select { |name| name == keep || pack_on?(LIFE_STATE_PACKS[name]) }
  def species_in(names, keep: nil) = names.select { |name| name == keep || pack_on?(SPECIES_PACKS[name]) }

  def all_worlds? = packs_off.empty? && hidden_world_ids.empty?

  # The worlds to list for one save
  def shown_worlds(game_save = open_save)
    return World.all if all_worlds?

    World.where(id: World.for_player(self).where.not(id: hidden_world_ids).ids | used_world_ids(game_save))
  end

  # Worlds where somebody lives or rests, or with a lot, photo or to-do the player has added something to
  def used_world_ids(game_save)
    @used_world_ids ||= {}
    @used_world_ids[game_save.id] ||= begin
      lots = game_save.save_lots.joins(:lot)
      changed = lots.where(<<~SQL.squish)
        save_lots.build_status <> 'not_started' OR save_lots.value IS NOT NULL OR save_lots.creator IS NOT NULL OR NULLIF(save_lots.notes, '') IS NOT NULL
        OR save_lots.owner_id IS NOT NULL OR save_lots.name <> lots.name OR save_lots.lot_type_id IS DISTINCT FROM lots.lot_type_id
      SQL
      ids = game_save.households.on_a_lot.pluck(:save_lot_id) + Death.in_save(game_save).pluck(:save_lot_id) +
            game_save.photos.where(record_type: "SaveLot").pluck(:record_id) + game_save.todos.pluck(:save_lot_id)

      changed.or(lots.where(id: ids.compact.uniq)).distinct.pluck("lots.world_id") | game_save.todos.where.not(world_id: nil).pluck(:world_id)
    end
  end

  # "38 of 46 packs, 1 world hidden"
  def packs_summary
    packs = packs_off.empty? ? "Every pack" : "#{packs_on.size} of #{ALL_PACKS.size} packs"
    hidden = World.where(id: hidden_world_ids).count
    hidden.zero? ? packs : "#{packs}, #{hidden} #{"world".pluralize(hidden)} hidden"
  end
end
