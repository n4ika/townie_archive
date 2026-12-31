class HouseholdsController < ApplicationController
  include SidebarLayout
  include Pagination

  FILTERS = %i[q world type generation ea_family home status].freeze

  before_action :set_household, except: %i[index new create]

  def index
    @households = Current.user.open_save.households
    @filters = params.slice(*FILTERS).permit(*FILTERS)
    @filters = @filters.except(:status) unless Current.user.shows?("household-status")
    @results = paginate(@households.matching(@filters).by_name)
               .includes(:sims, :pets, :unit, save_lot: { lot: :world })
  end

  def show
  end

  def new
    return redirect_to households_path unless turbo_frame_request?

    @household = Current.user.open_save.households.new(home_choice: params[:lot] && "lot-#{params[:lot]}")
  end

  def create
    @household = Current.user.open_save.households.new(household_params)

    if @household.save
      redirect_from_modal household_path(@household), notice: "#{@household.name} added."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
    redirect_to @household unless turbo_frame_request?
  end

  def update
    if @household.update(household_params)
      redirect_from_modal household_path(@household), notice: "Changes saved."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def confirm_destroy
    redirect_to @household unless turbo_frame_request?
  end

  # If anyone in the graveyard lived here, the pop-up asks whether they move to another household or go too
  def destroy
    if @household.headstones.exists?
      case params[:headstones]
      when "move"
        new_home = @household.game_save.households.where.not(id: @household.id).find_by(id: params[:move_to])
        return ask_again("Choose a household for the headstones.") unless new_home
      when "delete" then new_home = nil
      else return ask_again("Choose what happens to the headstones.")
      end
    end

    Household.transaction do
      new_home ? @household.move_headstones_to(new_home) : @household.delete_resting_sims
      @household.destroy!
    end
    redirect_from_modal households_path, notice: "#{@household.name} deleted."
  end

  private

  def ask_again(problem)
    @problem = problem
    render :confirm_destroy, status: :unprocessable_content
  end

  def set_household
    @household = Household.where(game_save: Current.user.game_saves).find(params[:id])
  end

  def household_params
    params.expect(household: %i[name home_choice funds generation ea_family roommates status gallery_url creator notes])
  end
end
