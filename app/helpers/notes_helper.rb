# Long notes are cut short on the page, with the whole note in a pop-up
module NotesHelper
  # Where a long note is cut
  NOTE_LETTERS = 320
  NOTE_LINES = 6

  # A note only a little longer than that shows in full, so Read more is never for just a few words
  ROOM_TO_SPARE = 1.3

  # The start of a long note, or nil when it's short enough to show in full
  def note_start(text)
    text = text.to_s.strip
    lines = text.lines
    return if text.length <= NOTE_LETTERS * ROOM_TO_SPARE && lines.size <= NOTE_LINES * ROOM_TO_SPARE

    start = lines.first(NOTE_LINES).join.strip
    start = start.truncate(NOTE_LETTERS, separator: /\s/, omission: "") if start.length > NOTE_LETTERS
    "#{start.sub(/[\s.,;:…]+\z/, "")}…"
  end
end
