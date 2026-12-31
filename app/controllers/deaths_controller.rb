# Records how a Sim or pet died, from pop-ups on a Sim's page, a household's page and the graveyard
class DeathsController < ApplicationController
  include SidebarLayout

  before_action :set_record
  before_action -> { redirect_to home_page unless turbo_frame_request? }, only: %i[new edit]
  before_action :set_death, only: %i[edit update destroy]

  def new
    return redirect_to edit_polymorphic_path([ @record, :death ]) if @record.death

    @death = Death.for(@record)
  end

  def create
    return redirect_from_modal(home_page, notice: "#{@record.name}'s death is already recorded.") if @record.death

    @death = Death.for(@record, death_params)
    return render :new, status: :unprocessable_content unless @death.record!

    redirect_from_modal home_page, notice: @death.ghost? ? "#{@record.name} is now a playable ghost." : "#{@record.name} is at rest in the graveyard."
  end

  def edit
  end

  def update
    @death.assign_attributes(death_params)
    return render :edit, status: :unprocessable_content unless @death.record!

    redirect_from_modal after_change, notice: "Changes saved."
  end

  # Brings them back to life
  def destroy
    @death.undo!
    redirect_from_modal home_page, notice: "#{@record.name} is alive again."
  end

  private

  def set_record
    households = Household.where(game_save: Current.user.game_saves)
    @record = params[:pet_id] ? Pet.where(household: households).find(params[:pet_id]) : Sim.where(game_save: Current.user.game_saves).find(params[:sim_id])
  end

  def set_death
    @death = @record.death or raise ActiveRecord::RecordNotFound
  end

  # Pets don't have a page
  def home_page = @record.is_a?(Pet) ? household_path(@record.household) : sim_path(@record)
  def after_change = @record.is_a?(Pet) ? graveyard_path : sim_path(@record)

  def death_params
    fields = %i[cause_choice own_cause happened resting_place cemetery_id save_lot_id note]
    fields += %i[ghost widow leave_clubs] if @record.is_a?(Sim)
    params.expect(death: fields)
  end
end
