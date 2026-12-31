# A click on a duck. duck_controller.js makes sure each duck only counts once.
class CollectedDucksController < ApplicationController
  def create
    Current.user.increment!(:ducks_collected) # adds in the database, so quick clicks in a parade all count
    head :no_content
  end
end
