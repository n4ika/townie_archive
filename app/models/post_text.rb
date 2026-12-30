require "cgi"

# Turns what's typed in a post into HTML. Not a database table. A few marks work, and anything else shows as typed:
#
#   ## A heading            **bold**              *italic*
#   - a list                1. a numbered list    [words](https://address)
#
# A blank line starts a new paragraph. Everything typed is escaped first, so HTML in a post shows as text.
class PostText
  TAGS = %w[p br h2 h3 ul ol li strong em a].freeze
  ATTRIBUTES = %w[href].freeze

  LINK = %r{\[([^\]\n]+)\]\((https?://[^\s()]+(?:\([^\s()]*\)[^\s()]*)*|/[^\s()]*)\)}

  def initialize(text)
    @text = text.to_s.gsub(/\r\n?/, "\n").strip
  end

  def to_html
    blocks.map do |kind, lines|
      case kind
      when :heading then "<h2>#{marks(lines.first)}</h2>"
      when :small_heading then "<h3>#{marks(lines.first)}</h3>"
      when :list then "<ul>#{items(lines)}</ul>"
      when :steps then "<ol>#{items(lines)}</ol>"
      else "<p>#{lines.map { |line| marks(line) }.join("<br>")}</p>"
      end
    end.join("\n")
  end

  # The words without any marks, on one line
  def plain
    blocks.flat_map(&:last).join(" ").gsub(LINK, '\1').gsub(/\*\*(.+?)\*\*/, '\1').gsub(/(?<![\w*])\*([^\s*][^*]*?)\*(?![\w*])/, '\1').gsub(/\s+/, " ").strip
  end

  # The first paragraph, cut at a word if it's long
  def summary(length)
    first = blocks.find { |kind, _| kind == :paragraph } || blocks.first
    return "" unless first

    words = PostText.new(first.last.join(" ")).plain
    return words if words.length <= length

    "#{words[0, length].sub(/\s+\S*\z/, "").sub(/[\s,;:.]+\z/, "")}…"
  end

  private

  # [ [ :paragraph, [ "line", "line" ] ], [ :list, [ "item" ] ] ]
  def blocks
    @blocks ||= @text.split("\n").each_with_object([]) do |line, found|
      kind, words =
        case line
        when /\A\s*\z/ then [ nil, nil ]
        when /\A###\s+(.+)/ then [ :small_heading, $1 ]
        when /\A##?\s+(.+)/ then [ :heading, $1 ]
        when /\A\s*[-*]\s+(.+)/ then [ :list, $1 ]
        when /\A\s*\d+[.)]\s+(.+)/ then [ :steps, $1 ]
        else [ :paragraph, line.strip ]
        end

      if kind && found.last&.first == kind && !%i[heading small_heading].include?(kind)
        found.last.last << words
      else
        found << [ kind, [ words ] ]
      end
    end.select(&:first)
  end

  def items(lines) = lines.map { |line| "<li>#{marks(line)}</li>" }.join

  def marks(line)
    links = []
    kept = line.gsub(LINK) { links << [ $1, $2 ]; "\u0000#{links.size - 1}\u0000" }

    emphasis(CGI.escapeHTML(kept)).gsub(/\u0000(\d+)\u0000/) do
      words, address = links[$1.to_i]
      %(<a href="#{CGI.escapeHTML(address)}">#{emphasis(CGI.escapeHTML(words))}</a>)
    end
  end

  def emphasis(text)
    text.gsub(/\*\*(.+?)\*\*/, '<strong>\1</strong>').gsub(/(?<![\w*])\*([^\s*][^*]*?)\*(?![\w*])/, '<em>\1</em>')
  end
end
