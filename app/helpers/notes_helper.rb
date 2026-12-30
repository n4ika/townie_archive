# Long notes are cut short on the page, with the whole note in a pop-up
module NotesHelper
  # Where a long note is cut
  NOTE_LETTERS = 320
  NOTE_LINES = 6

  # A note only a little longer than that shows in full, so Read more is never for just a few words
  ROOM_TO_SPARE = 1.3

  # Something that starts like a web address, up to the next space or quotation mark
  WEB_ADDRESS = %r{(?<![\w@/.])(?:https?://|www\.)[^\s<>"“”]+}i

  # The start of a long note, or nil when it's short enough to show in full
  def note_start(text)
    text = text.to_s.strip
    lines = text.lines
    return if text.length <= NOTE_LETTERS * ROOM_TO_SPARE && lines.size <= NOTE_LINES * ROOM_TO_SPARE

    start = lines.first(NOTE_LINES).join.strip
    start = start.truncate(NOTE_LETTERS, separator: /\s/, omission: "") if start.length > NOTE_LETTERS
    "#{start.sub(/[\s.,;:…]+\z/, "")}…"
  end

  # What a player wrote, with its web addresses as links. Everything else shows as typed, so HTML in a note is only text.
  def note_with_links(text)
    text, parts, place = text.to_s, [], 0

    text.scan(WEB_ADDRESS) do
      start = Regexp.last_match.begin(0)
      address = without_punctuation(Regexp.last_match[0])
      next unless address.match?(%r{\A(?:https?://)?[^/?#]*[^/?#.]\.[^/?#.]}i)
      # An address too long to fit was cut with the note, so it wouldn't open
      next if address.length >= NOTE_LETTERS && text.end_with?("#{address}…")

      parts << text[place...start] << outside_link(address, address.match?(/\Awww/i) ? "https://#{address}" : address)
      place = start + address.length
    end

    safe_join(parts << text[place..])
  end

  private

  # "https://example.com/pack)." is only the address, but an address that has both brackets keeps them
  def without_punctuation(address)
    loop do
      shorter = address.sub(/[.,;:!?'’*…]+\z/, "")
      shorter = shorter.chop if shorter.end_with?(")") && shorter.count(")") > shorter.count("(")
      shorter = shorter.chop if shorter.end_with?("]") && shorter.count("]") > shorter.count("[")
      return address if shorter == address

      address = shorter
    end
  end
end
