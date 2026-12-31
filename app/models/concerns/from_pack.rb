# For anything that comes with a pack. A few come with more than one, such as "City Living, Eco Lifestyle",
# and those stay while the player has any of them.
module FromPack
  extend ActiveSupport::Concern

  class_methods do
    # What the player's packs have. keep is an ID, or several, that stay anyway because they're already chosen.
    def for_player(user, keep: nil)
      everything = all
      return everything if user.packs_off.empty?

      gone = unscoped.distinct.pluck(:pack).compact.select { |packs| (packs.split(", ") - user.packs_off).empty? }
      everything.where.not(pack: gone).or(everything.where(pack: nil)).or(everything.where(id: keep))
    end
  end
end
