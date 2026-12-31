# The degrees on a Sim's University card. They only exist as pop-ups.
class EarnedDegreesController < ApplicationController
  include SidebarLayout

  before_action :set_sim
  before_action -> { @earned_degree = @sim.earned_degrees.find(params[:id]) }, only: %i[edit update destroy]
  before_action -> { redirect_to @sim unless turbo_frame_request? }, only: %i[new edit]

  def new
    @earned_degree = @sim.earned_degrees.new
  end

  def create
    @earned_degree = @sim.earned_degrees.new(degree_params)
    return render :new, status: :unprocessable_content unless @earned_degree.save

    @sim.update_columns(university_status: "graduated") if @sim.university_not_enrolled? # they have a degree now
    redirect_from_modal sim_path(@sim), notice: "Degree added."
  end

  def edit
  end

  def update
    if @earned_degree.update(degree_params)
      redirect_from_modal sim_path(@sim), notice: "Changes saved."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @earned_degree.destroy!
    redirect_from_modal sim_path(@sim), notice: "Degree removed."
  end

  private

  def set_sim
    @sim = Sim.where(game_save: Current.user.game_saves).find(params[:sim_id])
  end

  def degree_params
    params.expect(earned_degree: %i[university degree_id distinguished honors])
  end
end
