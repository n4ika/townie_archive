# The posts anyone can read. The newest few are on the front page too.
# Site updates have their own box and page, so they're left out of "All posts".
class PostsController < ApplicationController
  include Pagination
  include VisitorCounting

  allow_unauthenticated_access
  layout "posts"

  def index
    @kind = Post::SLUGS.key(params[:type])
    raise ActiveRecord::RecordNotFound if params[:type] && @kind.nil?

    posts = Post.live.newest_first
    @posts = paginate(@kind ? posts.where(kind: @kind) : posts.not_kind_update)
    count_visit
  end

  # Every video that's been the video of the week
  def favourites
    @posts = paginate(Post.live.favourites.newest_first)
    count_visit
  end

  # Drafts have a page too, but only you can open it
  def show
    posts = authenticated? && Current.user.admin? ? Post.all : Post.live
    @post = posts.find(params[:id])
    @kind = @post.kind
    count_visit
  end
end
