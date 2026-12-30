# The year in the open save: its seasons, and the holidays planned in them. HolidaysController has the holidays' pop-ups.
class CalendarsController < ApplicationController
  include SidebarLayout

  # A separate copy of the save, so a mistake doesn't show in the sidebar
  before_action -> { @game_save = GameSave.find(Current.user.open_save.id) }

  def show
    @holidays = @game_save.holidays.in_order.group_by(&:season)
  end

  # How long the seasons are. It's also in Save settings.
  def edit
    redirect_to calendar_path unless turbo_frame_request?
  end

  def update
    length = params.expect(game_save: [ :season_length ])[:season_length]
    @game_save.update(season_length: length) if length.present?
    redirect_from_modal calendar_path, notice: "Your seasons are #{@game_save.season_length_in_database} days long."
  end
end
