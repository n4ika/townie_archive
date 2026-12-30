# Adds and changes a Sim's relationships from the Relationships card. Adding takes two steps:
# choosing the other Sim, then the kind and label. A relationship is saved from the side it was last set on.
# The rest of the family follows: see FamilyChanges.
class SimRelationshipsController < ApplicationController
  include SidebarLayout

  before_action :set_sim
  before_action :set_relationship, only: %i[edit update confirm_removal]
  before_action -> { redirect_to @sim unless turbo_frame_request? }, only: %i[new edit family confirm_removal]

  def new
    @other = others.find_by(id: params[:other_sim_id])
    if @other
      @relationship = Relationship.new(sim: @sim, other_sim: @other)
    else
      @others = others.with_photos.includes(:household).by_name.to_a
    end
  end

  def create
    @other = others.find(params[:other_sim_id])
    @relationship = Relationship.new(sim: @sim, other_sim: @other, relationship_type: RelationshipType.find_by(id: params[:relationship_type_id]))

    if (added = save_with_family)
      redirect_from_modal sim_path(@sim), notice: "#{@other.name} is now #{@sim.first_name}'s #{@relationship.label_for(@sim).downcase}.#{and_family(added)}"
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    other = @relationship.other_than(@sim)
    if params[:remove].present?
      Relationship.transaction do
        changes = FamilyChanges.removing(@relationship)
        @relationship.destroy!
        changes.apply(ticked("removal"))
      end
      return redirect_from_modal sim_path(@sim), notice: "Removed #{other.name} from #{@sim.first_name}'s relationships."
    end

    # Only labels of the same kind: a friendship can't become a romance here
    type = RelationshipType.where(kind: @relationship.kind).find_by(id: params[:relationship_type_id])
    @relationship.set_from(@sim, type) if type
    @relationship.automatic = false # the player set it now

    if type && (added = save_with_family)
      redirect_from_modal sim_path(@sim), notice: "Relationship saved.#{and_family(added)}"
    else
      @relationship.errors.add(:base, "Choose a label") unless type
      render :edit, status: :unprocessable_content
    end
  end

  # The "This also adds" box, which loads again each time another label is chosen
  def family
    type = RelationshipType.find_by(id: params[:relationship_type_id])
    @relationship = Relationship.involving(@sim).find_by(id: params[:relationship_id]) ||
                    Relationship.new(sim: @sim, other_sim: others.find(params[:other_sim_id]))
    @relationship.set_from(@sim, type) if type
    @changes = FamilyChanges.saving(@relationship)
    render layout: false
  end

  def confirm_removal
    @changes = FamilyChanges.removing(@relationship)
  end

  private

  # Saves the relationship and whatever follows from it, all or nothing. Returns how many others were added, or nil if it can't be saved.
  def save_with_family
    return unless @relationship.valid?

    Relationship.transaction do
      changes = FamilyChanges.saving(@relationship)
      @relationship.save!
      changes.apply(ticked(@relationship.relationship_type_id))
    end
  end

  # The boxes left ticked. Nil means everything, for when the list hadn't loaded yet or was for another label.
  def ticked(list) = params[:family_for].to_s == list.to_s ? Array(params[:family]) : nil

  def and_family(added)
    " #{added} more #{"relationship".pluralize(added)} added in the family." if added.positive?
  end

  def set_sim
    @sim = Sim.where(game_save: Current.user.game_saves).find(params[:sim_id])
  end

  def set_relationship
    @relationship = Relationship.involving(@sim).find(params[:id])
  end

  def others
    @sim.game_save.sims.where.not(id: @sim.id)
  end
end
