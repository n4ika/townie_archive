# A degree a Sim has finished. They can have as many as they like.
class EarnedDegree < ApplicationRecord
  belongs_to :sim
  belongs_to :degree, optional: true

  enum :university, Sim::UNIVERSITIES.keys.index_by(&:itself), prefix: :at, validate: { allow_nil: true }

  # Distinguished only where the school specializes in the degree
  before_validation { self.distinguished = false unless degree&.distinguished_at?(university) }

  validates :degree, presence: true, if: :degree_id
  validate -> { errors.add(:base, "Choose a degree, a school or both") if degree.nil? && university.blank? }

  def name = degree&.name || "Degree not set"
  def university_name = Sim::UNIVERSITIES[university]
end
