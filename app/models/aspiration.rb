class Aspiration < ApplicationRecord
  include FromPack

  validates :name, :category, :age, :pack, presence: true
end
