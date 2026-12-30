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
end
