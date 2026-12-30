module PostsHelper
  def post_date(post) = tag.time(post.published_on.strftime("%b %-d, %Y"), datetime: post.published_on.iso8601)

  # The picture for a kind of post, in app/assets/images/posts. "all" is the one for every kind.
  def post_icon(kind, size)
    image_tag "posts/#{kind}.svg", alt: "", width: size, height: size, class: "post-icon"
  end

  # What's typed in a post, with its headings, lists and links
  def post_body(post)
    sanitize PostText.new(post.body).to_html, tags: PostText::TAGS, attributes: PostText::ATTRIBUTES
  end

  # Links to other people's websites open in a new tab
  def outside_link(words, address, **options)
    tag.a words, href: address, target: "_blank", rel: "noopener", title: "Opens in a new tab", **options
  end

  # "Read it on Pleasant Sims", or a link to the post's own page when there's more to see there
  def post_action(post)
    if post.source_url
      outside_link(post.source_name ? "Read it on #{post.source_name}" : "Open the link", post.source_url)
    elsif post.video_id
      link_to "Watch the video", post
    elsif post.more?
      link_to post.kind_guide? ? "Read the guide" : "Read more", post
    end
  end

  # The "new!" sticker comes off after a month
  def fresh_update?(post) = post.published_on > 30.days.ago.to_date

  # [ "Guides", "guide", its page ] for each kind, then all of them. Site updates are in the What's new box instead.
  def post_types
    Post::KINDS.except("update").map { |kind, name| [ name, kind, typed_posts_path(Post::SLUGS[kind]) ] } << [ "All posts", "all", posts_path ]
  end
end
