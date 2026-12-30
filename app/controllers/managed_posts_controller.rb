# Writing, changing and deleting posts
class ManagedPostsController < ApplicationController
  include SidebarLayout
  include AdminOnly
  include Pagination

  before_action :set_post, only: %i[edit update destroy]

  def index
    @drafts = Post.drafts.newest_first
    @posts = paginate(Post.where(published: true).newest_first)
  end

  def new
    @post = Post.new(kind: "find", published_on: Date.current)
  end

  def create
    @post = Post.new(post_params)
    save_post :new
  end

  def edit
  end

  def update
    @post.assign_attributes(post_params)
    save_post :edit
  end

  def destroy
    @post.destroy!
    redirect_to managed_posts_path, notice: "Post deleted."
  end

  private

  # Two buttons save the form: one posts it, and the other keeps it as a draft
  def save_post(form)
    @post.published = params[:draft].blank?

    if @post.save
      @post.picture.purge if @post.remove_picture && params.dig(:post, :picture).blank? && @post.picture.attached?
      redirect_to post_path(@post), notice: saved_message
    else
      render form, status: :unprocessable_content
    end
  end

  def saved_message
    return "Saved as a draft. Only you can see it." unless @post.published?

    @post.live? ? "It's on the website." : "Saved. It shows on #{@post.published_on.to_fs(:long)}."
  end

  def set_post
    @post = Post.find(params[:id])
  end

  def post_params
    params.expect(post: %i[title kind body source_name source_url video_url favourite published_on picture remove_picture])
  end
end
