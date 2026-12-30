require "test_helper"

class PostTest < ActiveSupport::TestCase
  test "needs something to show, and a video to be the favourite" do
    assert_not Post.new(kind: "find", title: "Empty").valid?
    assert Post.new(kind: "find", title: "Linked", source_url: "https://example.com/a").valid?
    assert_not Post.new(kind: "find", title: "Favourite", body: "Hi", favourite: true).valid?
  end

  test "links have to be web addresses, and videos have to be on YouTube" do
    assert_not Post.new(kind: "find", title: "A", source_url: "javascript:alert(1)").valid?
    assert_not Post.new(kind: "find", title: "A", video_url: "https://example.com/watch?v=8wu93ZjF8YQ").valid?
  end

  test "finds the video in every kind of YouTube link" do
    %w[https://youtube.com/watch?v=8wu93ZjF8YQ&is=3l4q https://youtu.be/8wu93ZjF8YQ?si=x https://www.youtube.com/watch?app=desktop&v=8wu93ZjF8YQ
       https://www.youtube.com/shorts/8wu93ZjF8YQ].each { |link| assert_equal "8wu93ZjF8YQ", Post.new(video_url: link).video_id, link }
  end

  test "text turns into safe HTML" do
    html = PostText.new("Hi <script>\n\n## Heading\n1. one\n2. two\n\n[words](https://a.co/?a=1&b=2) and [bad](javascript:x)").to_html
    assert_includes html, "<p>Hi &lt;script&gt;</p>"
    assert_includes html, "<h2>Heading</h2>"
    assert_includes html, "<ol><li>one</li><li>two</li></ol>"
    assert_includes html, %(<a href="https://a.co/?a=1&amp;b=2">words</a> and [bad](javascript:x))
  end

  test "the summary is the first paragraph, cut between words" do
    assert_equal "Bold start", PostText.new("**Bold** start\n\nThe rest").summary(50)
    assert_equal "One two…", PostText.new("One two three four").summary(10)
  end
end
