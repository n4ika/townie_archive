# "Packs and worlds": what the player plays with, for every save
class PacksController < ApplicationController
  include SidebarLayout

  def edit
    return redirect_to account_path unless turbo_frame_request?

    @worlds = World.order(:position).group_by(&:pack_type)
    @used = Current.user.used_world_ids(Current.user.open_save)
  end

  def update
    Current.user.update!(packs_on: params.expect(packs: []), chosen_world_ids: params.expect(worlds: []))
    Current.user.finish_setup("packs")
    redirect_from_modal url_from(request.referer) || account_path, notice: "Changes saved."
  end
end
