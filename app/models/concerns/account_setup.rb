# The "Make it yours" card on the dashboard. It belongs to the account, not to a save,
# so only new accounts get it, and it's gone for good once it's finished or skipped.
module AccountSetup
  extend ActiveSupport::Concern

  SETUP_STEPS = %w[theme packs shown_parts].freeze

  included do
    before_create -> { self.setup_left = SETUP_STEPS }
  end

  def finish_setup(*steps)
    update!(setup_left: setup_left - steps) if setup_left.intersect?(steps)
  end
end
