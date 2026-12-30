require "test_helper"

class LandingTest < ActionDispatch::IntegrationTest
  test "signed-out visitors get the front page, with what search engines and link previews read" do
    get root_url
    assert_response :success
    assert_select "h1", "Sims 4 finds, guides and ideas"
    assert_select "a[href='#{new_registration_path}']", /Start/
    assert_select "a[href='#{new_session_path}']", "Sign in"
    assert_select "meta[name=description][content*='Sims 4']"
    assert_select "link[rel=canonical][href='#{root_url}']"
    assert_select "meta[property='og:title']"
    assert_select "script[type='application/ld+json']", /WebApplication/
    assert_select ".app-shell", 0 # no sidebar
  end

  test "has a sign-in form of its own, and every kind of post to browse" do
    get root_url
    assert_select "form[action='#{session_path}'] input[name=password]", 1
    assert_select "form[action='/auth/discord'][method=post] button", "Sign in with Discord"
    assert_select ".post-types a", Post::KINDS.size # every kind but site updates, and All posts
    assert_select ".post-types a", { text: "Site updates", count: 0 }
  end

  test "shows the five newest posts, and no drafts" do
    6.times { |number| Post.create!(kind: "thought", title: "Thought #{number}", body: "Hm.", published: true, published_on: (number + 1).days.ago) }
    Post.create!(kind: "guide", title: "Not finished", body: "Later.")
    get root_url
    assert_select ".post-card", 5
    assert_select ".post-card h2", "Thought 0"
    assert_select ".post-card h2", { text: "Not finished", count: 0 }
    assert_select ".post-card-newest", 1
  end

  test "site updates are in the What's new box, not with the other posts" do
    4.times { |number| Post.create!(kind: "update", title: "Update #{number}", body: "Better.", published: true, published_on: (number + 1).days.ago) }
    get root_url
    assert_select ".post-card", 0
    assert_select ".whats-new li", 3
    assert_select ".whats-new li:first-child strong", "Update 0"
    assert_select ".whats-new a[href='#{updates_path}']", "All updates"
    assert_select ".new-sticker", 1

    get posts_url
    assert_select ".post-list li", 0
    get typed_posts_url("site-updates")
    assert_select ".post-list li", 4

    travel_to(40.days.from_now) { get root_url }
    assert_select ".new-sticker", 0
  end

  test "works before there are any posts or a favourite video" do
    get root_url
    assert_select ".post-card", 0
    assert_select ".video-of-the-week", 0
  end

  test "the newest favourite is the video of the week" do
    video("Older one", 9.days.ago)
    video("This week's", 1.day.ago)
    get root_url
    assert_select ".video-of-the-week strong", "This week's"
    assert_select ".video-of-the-week .video[data-video-id-value='8wu93ZjF8YQ'][data-video-popup-value=true]"
    assert_select "iframe", 0 # nothing from YouTube plays until it's clicked

    get favourites_posts_url
    assert_select ".post-list li", 2
  end

  test "the yellow paper has an idea, and the rest for its button" do
    get root_url
    assert_includes LandingHelper::IDEAS, css_select(".try-this p").text
    assert_equal LandingHelper::IDEAS.sort, JSON.parse(css_select(".try-this").first["data-ideas-list-value"]).sort
  end

  test "signed-in players still get their dashboard" do
    sign_in_as users(:one)
    get root_url
    assert_response :success
    assert_select ".landing", 0
    assert_select ".sidebar-nav a[href='#{posts_path}']", "Posts"
  end

  test "the Ko-fi button only shows once there's a link" do
    get root_url
    assert_select "a", { text: "Support on Ko-fi", count: Site.const_defined?(:KOFI_URL) && Site::KOFI_URL.present? ? 1 : 0 }
  end

  private

  def video(title, day)
    Post.create!(kind: "find", title: title, video_url: "https://youtube.com/watch?v=8wu93ZjF8YQ&is=abc", favourite: true, published: true, published_on: day)
  end
end
