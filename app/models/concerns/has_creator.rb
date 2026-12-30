# For records that can say who made them, such as a builder's Gallery ID. It's optional.
module HasCreator
  extend ActiveSupport::Concern

  included do
    normalizes :creator, with: ->(creator) { creator.squish.presence }
    validates :creator, length: { maximum: 100 }
  end
end
