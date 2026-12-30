# The pop-up for the "Save settings" card on the dashboard
class SaveSettingsController < ApplicationController
  include SidebarLayout

  before_action -> { @game_save = Current.user.game_saves.find(params[:game_save_id]) }

  def edit
    redirect_to root_path unless turbo_frame_request?
  end

  def update
    if @game_save.update(params.expect(game_save: [ *SaveSettings::SETTINGS.keys, :house_rules ]))
      redirect_from_modal root_path, notice: "Changes saved."
    else
      render :edit, status: :unprocessable_content
    end
  end
end
