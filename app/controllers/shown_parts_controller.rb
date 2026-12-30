# "Choose what shows": the details and dashboard sections this player wants to see
class ShownPartsController < ApplicationController
  include SidebarLayout

  def edit
    redirect_to account_path unless turbo_frame_request?
  end

  def update
    Current.user.update!(shown_parts: params.expect(shown: []))
    Current.user.finish_setup("shown_parts")
    redirect_from_modal url_from(request.referer) || account_path, notice: "Changes saved."
  end

  # "Hide this" on an empty dashboard card
  def destroy
    Current.user.hide_part(params[:part])
    redirect_to root_path, notice: "Hidden. To bring it back, go to Account settings and use Choose what shows.", status: :see_other
  end
end
