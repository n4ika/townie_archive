# The duck from Nothing Serious. It hides around the website, and duck_controller.js decides when it visits.
module DucksHelper
  VISITOR_LINES = [ "quack.", "have you saved your game?", "nice save. very serious.", "i live here now.", "one more household. then bed.", "excuse me." ].freeze
  GOODBYE_LINES = [ "ok bye.", "places to be.", "i'll see myself out.", "my ride is here.", "back to the pond.", "you didn't see me.", "wait for it..." ].freeze # just before the parade
  GRAVEYARD_LINES = [ "a respectful quack.", "shh.", "nice flowers.", "i'm not a ghost. i checked." ].freeze
  DONE_LINES = [ "quack! nothing left to do.", "very organized.", "time to play." ].freeze
  LEADER_LINES = [ "quack quack quack quack quack quack", "left, right, left, right.", "keep up, everyone!", "make way, please." ].freeze
  MARCHER_LINES = [ "quack!", "hi!", "hello!", "wheee!", "boing.", "that tickles.", "are we there yet?" ].freeze

  # Visitors get them too. Players can turn them off in "Choose what shows".
  def ducks? = !authenticated? || Current.user.shows?("ducks")

  def all_done_duck = ducks? ? render("ducks/duck", lines: DONE_LINES, style: "duck-standing", daily: "to-do") : ""
end
