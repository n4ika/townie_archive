class Activity < ApplicationRecord
  include FromPack

  validates :name, :category, :pack, presence: true
end
