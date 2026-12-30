require "test_helper"

class NotesHelperTest < ActionView::TestCase
  include PostsHelper

  test "web addresses become links that open in a new tab" do
    link = links("Made by Willow: https://www.patreon.com/posts/cottage-123?utm=1&b=2").sole

    assert_equal "https://www.patreon.com/posts/cottage-123?utm=1&b=2", link["href"]
    assert_equal link["href"], link.text
    assert_equal [ "_blank", "noopener" ], [ link["target"], link["rel"] ]
  end

  test "www addresses open too, and look the way they were typed" do
    link = links("See www.example.com/builds").sole
    assert_equal [ "https://www.example.com/builds", "www.example.com/builds" ], [ link["href"], link.text ]
  end

  test "punctuation after an address isn't part of it" do
    { "Try https://example.com/a." => "https://example.com/a", "(https://example.com/a)" => "https://example.com/a",
      "https://example.com/a, then rest" => "https://example.com/a", "https://en.wikipedia.org/wiki/Sims_(game)" => "https://en.wikipedia.org/wiki/Sims_(game)",
      "[https://example.com/a]!" => "https://example.com/a" }.each do |note, address|
      assert_equal [ address ], links(note).map { |link| link["href"] }, note
      assert_equal note, text(note)
    end
  end

  test "every address in a note works, and the rest of it stays as typed" do
    note = "One\nhttps://example.com/1\n\nTwo https://example.com/2 & <b>three</b>"
    assert_equal 2, links(note).size
    assert_equal note, text(note)
    assert_empty Nokogiri::HTML5.fragment(note_with_links(note)).css("b")
  end

  test "only web addresses become links" do
    [ "javascript:alert(1)", "me@www.example.com", "https://", "http://localhost", "www.", "3.5 stars", "", nil ].each do |note|
      assert_empty links(note), note.inspect
    end
    assert_empty Nokogiri::HTML5.fragment(note_with_links(%(https://example.com/"onclick="alert(1)))).css("[onclick]")
  end

  test "an address that was cut with a long note isn't a link" do
    long = "https://example.com/#{"a" * 600}"
    assert_empty links(note_start(long))
    assert_equal long, links(long).sole["href"]
  end

  private

  def links(note) = Nokogiri::HTML5.fragment(note_with_links(note)).css("a").to_a
  def text(note) = Nokogiri::HTML5.fragment(note_with_links(note)).text
end
