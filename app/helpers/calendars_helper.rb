module CalendarsHelper
  # "Fall, day 12, a Thursday"
  def holiday_date(holiday) = "#{season_name(holiday.season)}, day #{holiday.day}, a #{holiday.weekday}"

  # "Day off" on the calendar, or nothing if it's an ordinary day
  def day_off_note(holiday)
    { "everyone" => "Day off", "school" => "No school" }[holiday.day_off]
  end

  # [ "12, Thursday", 12 ] for the Day menu
  def day_options(length)
    (1..length).map { |day| [ "#{day}, #{Holiday::WEEKDAYS[(day - 1) % 7]}", day ] }
  end

  # Days with more than one holiday, such as "Fall, day 12"
  def crowded_days(holidays)
    holidays.flat_map do |season, list|
      list.group_by(&:day).filter_map { |day, same_day| "#{season_name(season)}, day #{day}" if same_day.many? }
    end
  end
end
