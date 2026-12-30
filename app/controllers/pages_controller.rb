# Pages anyone can read, signed in or not
class PagesController < ApplicationController
  allow_unauthenticated_access
  layout "pages"

  def about
  end

  def help
  end

  def terms
  end

  def privacy
  end

  # What's new comes from the Site updates posts
  def updates
    @posts = Post.live.kind_update.newest_first.limit(10)
  end
end
