# Something on the front page: a guide, a find, a thought, Sims news or a site update. Only admin accounts write them.
class Post < ApplicationRecord
  KINDS = { "guide" => "Guides", "challenge" => "Challenges", "find" => "Finds", "thought" => "Thoughts",
            "news" => "Sims news", "update" => "Site updates" }.freeze

  ABOUT = {
    "guide" => "How I play, and how I keep track of it.",
    "challenge" => "Challenges to try in your save.",
    "find" => "Guides, videos and other Sims things I came across and wanted to keep.",
    "thought" => "Ideas and opinions, long and short.",
    "news" => "What's new in The Sims 4.",
    "update" => "What's changed on this website."
  }.freeze

  # The words in addresses, such as /posts/type/sims-news
  SLUGS = KINDS.transform_values(&:parameterize).freeze

  WEB_ADDRESS = %r{\Ahttps?://[^\s/]+\.[^\s]+\z}i
  VIDEO = %r{\Ahttps?://(?:www\.|m\.)?(?:youtube\.com/(?:watch\?(?:.*&)?v=|shorts/|live/|embed/)|youtu\.be/)([\w-]{11})(?![\w-])}i
  PICTURE_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_PICTURE = 5.megabytes
  SUMMARY = 260

  has_one_attached :picture
  attribute :remove_picture, :boolean # only for the form

  # Prefixed, because "find" and "update" already mean something to Rails
  enum :kind, KINDS.keys.index_by(&:itself), prefix: true, validate: true

  normalizes :title, :source_name, with: ->(text) { text.squish.presence }
  normalizes :source_url, :video_url, with: ->(url) { url.strip.presence }

  before_validation -> { self.published_on ||= Date.current }

  validates :title, presence: true, length: { maximum: 150 }
  validates :source_name, length: { maximum: 80 }
  validates :source_url, format: { with: WEB_ADDRESS, message: "must start with https://" }, length: { maximum: 2000 }, allow_nil: true
  validates :video_url, format: { with: VIDEO, message: "must be a link to a YouTube video" }, allow_nil: true
  validate :something_to_show
  validate :favourite_has_a_video
  validate :picture_is_a_picture

  scope :newest_first, -> { order(published_on: :desc, id: :desc) }
  scope :live, -> { where(published: true, published_on: ..Date.current) }
  scope :drafts, -> { where(published: false) }
  scope :favourites, -> { where(favourite: true) }

  def self.human_attribute_name(attribute, options = {})
    { "source_url" => "Link", "source_name" => "Where it's from", "video_url" => "YouTube link", "body" => "Post" }[attribute.to_s] || super
  end

  # The newest favourite is the video of the week
  def self.favourite_video = live.favourites.newest_first.first

  def kind_name = KINDS[kind]
  def slug = SLUGS[kind]
  def live? = published? && published_on <= Date.current

  # YouTube's own name for the video, from any of its kinds of link
  def video_id = video_url.to_s[VIDEO, 1]

  # The start of the post, for the front page and lists
  def summary = PostText.new(body).summary(SUMMARY)

  # Whether its own page has more than the summary
  def more? = PostText.new(body).plain != summary

  # The bucket is private, so the address is signed and stops working after two days. It's the same all day, so browsers can keep the picture.
  def picture_address
    picture.url(expires_in: 2.days, time: Time.now.utc.beginning_of_day) if picture.attached? && picture.blob.persisted?
  end

  # Makes addresses readable: /posts/8-new-themes-are-here
  def to_param = "#{id}-#{title_in_database.to_s.parameterize}"

  private

  def something_to_show
    errors.add(:base, "Write something, or add a link or a video") if body.blank? && source_url.blank? && video_url.blank?
  end

  def favourite_has_a_video
    errors.add(:base, "Add a YouTube link to make this the video of the week") if favourite? && video_url.blank?
  end

  def picture_is_a_picture
    return unless picture.attached? && attachment_changes["picture"]

    errors.add(:base, "Choose a JPG, PNG or WebP picture") unless picture.content_type.in?(PICTURE_TYPES)
    errors.add(:base, "That picture is over 5 MB. Make it smaller, then try again.") if picture.byte_size > MAX_PICTURE
  end
end
