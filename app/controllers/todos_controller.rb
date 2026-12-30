# The to-do list for the open save, and the pop-ups for adding and changing one from any page
class TodosController < ApplicationController
  include SidebarLayout

  # How many finished ones show before "Show all"
  DONE_ROWS = 5

  before_action :set_todo, only: %i[edit update check destroy]

  def index
    @todo = open_save.todos.new(kind: tab || "play")
    load_list
  end

  def new
    return redirect_to todos_path unless turbo_frame_request?

    @todo = chosen_save.todos.new(about_key: params[:about])
  end

  def create
    @todo = chosen_save.todos.new(todo_params)

    if turbo_frame_request?
      return render :new, status: :unprocessable_content unless @todo.save

      redirect_from_modal back, notice: "To-do added."
    elsif @todo.save
      flash[:todo_added] = true # keeps you in the box, to add another
      redirect_to todos_path(kind: (tab if tab == @todo.kind))
    else
      load_list
      render :index, status: :unprocessable_content
    end
  end

  def edit
    redirect_to todos_path unless turbo_frame_request?
  end

  def update
    if @todo.update(todo_params)
      redirect_from_modal back, notice: "Changes saved."
    else
      render :edit, status: :unprocessable_content
    end
  end

  # The box beside a to-do. The row stays where it is until the page is opened again, so a slip is easy to undo.
  def check
    @todo.update!(done: params.expect(todo: [ :done ])[:done])

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to back }
    end
  end

  def destroy
    @todo.destroy!
    redirect_from_modal back, notice: "To-do deleted."
  end

  def clear_done
    open_save.todos.finished.reorder(nil).delete_all
    redirect_to todos_path, notice: "Finished to-dos cleared.", status: :see_other
  end

  private

  def open_save = Current.user.open_save
  def tab = params[:tab].presence_in(Todo::KINDS.keys) || params[:kind].presence_in(Todo::KINDS.keys)
  def back = url_from(request.referer) || todos_path

  # A page can belong to a save that isn't the open one, so its Add to-do says which
  def chosen_save = Current.user.game_saves.find_by(id: params[:save]) || open_save

  def set_todo
    @todo = Todo.where(game_save: Current.user.game_saves).find(params[:id])
  end

  def load_list
    todos = open_save.todos
    @tab = tab
    @counts = todos.unfinished.reorder(nil).group(:kind).count
    @unfinished = todos.unfinished.with_about
    @unfinished = @unfinished.where(kind: @tab) if @tab
    @done_count = todos.finished.count
    @finished = todos.finished.with_about
    @finished = @finished.limit(DONE_ROWS) unless params[:done] == "all"
    @dashboard = Dashboard.new(open_save)
  end

  def todo_params
    params.expect(todo: %i[body kind about_key])
  end
end
