module TodosHelper
  TODO_CHIPS = { "play" => "chip-green", "prep" => "chip-yellow", "idea" => "chip-purple", "other" => "chip-teal" }.freeze

  TODO_CARD_ROWS = 8     # on a Sim, household, lot or world page
  DASHBOARD_ROWS = 5     # on the dashboard, with what to sort out
  LEAST_TODOS = 2        # that the dashboard shows, however much there is to sort out

  def todo_chip(todo) = tag.span(Todo::KINDS[todo.kind], class: "chip #{TODO_CHIPS[todo.kind]}")

  # What's left to do on a record's page. It's asked for twice, by the button and the card.
  def todos_for(record)
    @todos_for ||= {}
    @todos_for[record] ||= todo_save(record).todos.for_page(record).unfinished.with_about.to_a
  end

  # The button at the top of a page, until there's a card with its own link
  def todo_button?(record) = Current.user.shows?("todo-menu") && todos_for(record).empty?

  # Worlds are the same in every save, so theirs go in the open one
  def todo_save(record) = record.is_a?(World) ? Current.user.open_save : record.game_save

  def add_todo_path(record) = new_todo_path(about: Todo.key_for(record), save: todo_save(record).id)

  # [ [ "Households", [ [ name, "household-1" ], ... ] ], ... ], leaving out what the save doesn't have
  def about_groups(game_save)
    {
      "Households" => game_save.households.by_name.map { |household| [ household.name, household ] },
      "Sims" => game_save.sims.by_name.includes(:household).map { |sim| [ with_place(sim.name, sim.household&.name), sim ] },
      "Worlds" => Current.user.shown_worlds(game_save).order(:name).map { |world| [ world.name, world ] },
      "Lots" => game_save.shown_lots.includes(lot: :world).order(:name, :id).map { |save_lot| [ with_place(save_lot.name, save_lot.world.name), save_lot ] }
    }.reject { |_, rows| rows.empty? }.transform_values { |rows| rows.map { |name, record| [ name, Todo.key_for(record) ] } }.to_a
  end

  # What the website has spotted, as [ text, where to fix it, what an Ignore button sends ], without the ignored ones
  def rows_to_sort_out(dashboard)
    return [] if dashboard.blank?

    labels = {
      sims: [ "Sim doesn't have a household", "Sims don't have a household", sims_path(household: "none", anchor: "list") ],
      mods: [ "required mod or CC isn't installed", "required mods or CC aren't installed", mods_path(status: "missing", importance: "required", anchor: "list") ],
      clubs: [ "club doesn't have a leader", "clubs don't have a leader", clubs_path ],
      dynasties: [ "dynasty doesn't have a head", "dynasties don't have a head", dynasties_path ]
    }

    off = [ (:clubs unless Current.user.clubs?), (:dynasties unless Current.user.dynasties?) ]
    dashboard.to_sort_out.except(*off).filter_map do |kind, count|
      one, many, path = labels[kind]
      warning = warning_params("to_sort_out_#{kind}", dashboard.game_save, count)
      [ "#{count} #{count == 1 ? one : many}", path, warning ] if count.positive? && !warning_dismissed?(warning)
    end
  end

  private

  def with_place(name, place) = place ? "#{name} (#{place})" : name
end
