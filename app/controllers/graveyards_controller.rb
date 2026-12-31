# Everyone who's at rest in the open save. Playable ghosts stay on the Sims page.
class GraveyardsController < ApplicationController
  include SidebarLayout

  def show
    @game_save = Current.user.open_save
    @deaths = Death.in_save(@game_save).at_rest.order(created_at: :desc, id: :desc)
                   .preload(:save_lot, :household, sim: Photo::SMALL, pet: Photo::SMALL).to_a
  end
end
