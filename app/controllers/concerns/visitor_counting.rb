# Counts visits that start on the landing page or a post. Your number is only kept in your own session cookie,
# so refreshing or opening more pages doesn't count twice. Signed-in players aren't counted.
module VisitorCounting
  BOTS = /bot|crawl|spider|slurp|preview|monitor|facebookexternalhit|curl|wget|headless/i

  extend ActiveSupport::Concern

  private

  def count_visit
    return if authenticated? || session[:visitor_number] || !request.get? || request.user_agent.blank? || request.user_agent.match?(BOTS)

    session[:visitor_number] = VisitorCount.add
  end
end
