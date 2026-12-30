module LandingHelper
  LANDING_TITLE = "Townie Archive · A free tracker for your Sims 4 saves"
  LANDING_DESCRIPTION = "Keep track of your Sims 4 households, Sims, lots, clubs, dynasties, and the mods and CC each save needs. " \
                        "Free, with no ads, in your browser. Nothing to install."

  # For the "Try this!" paper. One shows at random, and "Give me another idea" goes through the rest. Add as many as you like.
  IDEAS = [
    "Pick the townie you know the least about. Give them a home, a job and one grudge.",
    "Let your messiest household host dinner for your tidiest one.",
    "Move someone into the smallest empty lot you have, with only §2,000.",
    "Find a Sim with no friends and don't stop until they have three.",
    "Give a teen the career their parents would hate.",
    "Open a small business that only makes sense in this neighbourhood.",
    "Send two rivals on vacation together. See who comes home happy.",
    "Rebuild the lot you always scroll past.",
    "Start a club for something nobody in town is good at.",
    "Choose a new heir by whoever walks past the house next.",
    "Play the household you've left alone the longest, for one full week.",
    "Let an elder finish something they started as a teen."
  ].freeze

  # Set Site::KOFI_URL once the Ko-fi page exists. Until then, Ko-fi buttons and the blurb stay hidden.
  def kofi_url
    Site.const_defined?(:KOFI_URL) ? Site::KOFI_URL.presence : nil
  end

  # Details for search engines and AI tools: what this website is, in a form they read directly
  def landing_structured_data
    {
      "@context": "https://schema.org",
      "@type": "WebApplication",
      name: Site::NAME,
      url: root_url,
      description: LANDING_DESCRIPTION,
      applicationCategory: "GameApplication",
      operatingSystem: "Any (runs in a web browser)",
      offers: { "@type": "Offer", price: "0", priceCurrency: "USD" },
      creator: { "@type": "Organization", name: Site::MAKER, url: Site::MAKER_URL }
    }.to_json
  end
end
