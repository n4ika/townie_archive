require "test_helper"

class PostsTest < ActionDispatch::IntegrationTest
  setup do
    @guide = Post.create!(kind: "guide", title: "How I track rotations", body: "The start.\n\n## Then\n- **one**\n- two", published: true, published_on: "2026-12-27")
    @find = Post.create!(kind: "find", title: "A good read", body: "Worth it.", source_name: "Pleasant Sims", source_url: "https://pleasantsims.com/x",
                         published: true, published_on: "2026-12-26")
    @draft = Post.create!(kind: "guide", title: "Half done", body: "Hm.", published_on: "2026-12-28")
    travel_to Time.zone.local(2026, 12, 30, 12)
  end

  test "anyone can browse posts by type" do
    get posts_url
    assert_response :success
    assert_select ".post-list h2", "December 2026"
    assert_select ".post-list li", 2

    get typed_posts_url("finds")
    assert_select "h1", 1
    assert_select ".post-list li", 1
    assert_select ".post-types a[aria-current=page]", "Finds"

    get typed_posts_url("thoughts")
    assert_select ".empty-state", /Nothing here yet/
    get typed_posts_url("nonsense")
    assert_response :not_found
  end

  test "a post has its own page" do
    get post_url(@guide)
    assert_select "h1", "How I track rotations"
    assert_select ".post-text h2", "Then"
    assert_select ".post-text li strong", "one"

    get post_url(@find)
    assert_select ".post-text a[href='https://pleasantsims.com/x'][target=_blank]", "Read it on Pleasant Sims"
  end

  test "drafts and later posts stay hidden" do
    later = Post.create!(kind: "news", title: "Next week", body: "Soon.", published: true, published_on: "2027-01-06")
    [ @draft, later ].each do |post|
      get post_url(post)
      assert_response :not_found
    end

    users(:one).update!(admin: true)
    sign_in_as users(:one)
    get post_url(@draft)
    assert_response :success
    assert_select "header a", "Edit"
  end

  test "signed-in players keep their menu" do
    sign_in_as users(:one)
    get posts_url
    assert_select "#sidebar"
    assert_select ".types-row a", Post::KINDS.size + 1
    assert_select "h1", 1
  end

  test "only admins can write posts" do
    get managed_posts_url
    assert_redirected_to new_session_url
    sign_in_as users(:one)
    get managed_posts_url
    assert_response :not_found
    assert_no_difference("Post.count") { post managed_posts_url, params: { post: { title: "Hi", kind: "thought", body: "Hi" } } }
  end

  test "writing, changing and deleting a post" do
    users(:one).update!(admin: true)
    sign_in_as users(:one)
    get new_managed_post_url
    assert_response :success

    post managed_posts_url, params: { draft: "1", post: { title: "New", kind: "thought", body: "Hello", published_on: "2026-12-30" } }
    written = Post.newest_first.first
    assert_redirected_to post_url(written)
    assert_not written.published?

    get managed_posts_url
    assert_select ".post-list h2", "Drafts"

    patch managed_post_url(written), params: { post: { title: "Newer" } }
    assert_predicate written.reload, :live?
    assert_equal "Newer", written.title

    patch managed_post_url(written), params: { post: { title: "" } }
    assert_response :unprocessable_content

    assert_difference("Post.count", -1) { delete managed_post_url(written) }
  end

  test "a picture can be added and removed" do
    users(:one).update!(admin: true)
    sign_in_as users(:one)
    picture = Rack::Test::UploadedFile.new(Rails.public_path.join("icon.png"), "image/png")
    patch managed_post_url(@guide), params: { post: { picture: picture } }
    assert_predicate @guide.reload.picture, :attached?
    get post_url(@guide)
    assert_select "img.post-picture"

    patch managed_post_url(@guide), params: { post: { remove_picture: "1" } }
    assert_not @guide.reload.picture.attached?
  end
end
