# Holidays only exist as pop-ups on the calendar
class HolidaysController < ApplicationController
  include SidebarLayout

  before_action -> { redirect_to calendar_path unless turbo_frame_request? }, only: %i[show new edit]
  before_action :set_holiday, only: %i[show edit update destroy]

  def show
  end

  def new
    season = params[:season].presence_in(Holiday::SEASONS) || "spring"
    @holiday = Current.user.open_save.holidays.new(season: season, day: params[:day].to_i.clamp(1, Holiday::LONGEST_SEASON))
  end

  def create
    @holiday = Current.user.open_save.holidays.new(holiday_params)

    if @holiday.save
      redirect_from_modal calendar_path(anchor: @holiday.season), notice: "#{@holiday.name} added."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @holiday.update(holiday_params)
      redirect_from_modal calendar_path(anchor: @holiday.season), notice: "Changes saved."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @holiday.destroy!
    redirect_from_modal calendar_path(anchor: @holiday.season), notice: "#{@holiday.name} deleted."
  end

  private

  def set_holiday
    @holiday = Holiday.where(game_save: Current.user.game_saves).find(params[:id])
  end

  def holiday_params
    params.expect(holiday: [ :name, :season, :day, :day_off, :own_traditions, :notes, { traditions: [] } ])
  end
end
