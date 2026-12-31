require "test_helper"

class AccountSetupTest < ActionDispatch::IntegrationTest
  test "a new account gets the card, and saving each pop-up finishes its step" do
    sign_up
    get root_url
    assert_select ".account-setup .steps-done", "0 of 3 done"
    assert_select ".account-setup a[data-turbo-frame=modal]", 3

    # Keeping the standard theme counts too
    patch look_url, params: { look: { look_colors: "standard", look_background: "dots", look_letters: "highlighter" } }
    get root_url
    assert_select ".account-setup .steps-done", "1 of 3 done"
    assert_select ".account-setup a[href='#{edit_look_path}']", 0

    patch packs_url, params: { packs: PackChoices::ALL_PACKS, worlds: World.ids }
    patch shown_parts_url, params: { shown: [ "", *ShownParts::ALL ] }
    get root_url
    assert_select ".account-setup", 0
  end

  test "a theme that doesn't save doesn't finish the step" do
    sign_up
    patch look_url, headers: { "Turbo-Frame" => "modal" }, params: { look: { look_colors: "plaid" } }
    assert_equal AccountSetup::SETUP_STEPS, new_user.setup_left
  end

  test "skipping hides it for good, even with a new save" do
    sign_up
    delete account_setup_url
    assert_redirected_to root_url
    assert_empty new_user.setup_left

    post game_saves_url, params: { game_save: { name: "Second save" } }
    get root_url
    assert_select ".account-setup", 0
  end

  test "an account from before never sees it, even with a new save" do
    sign_in_as users(:one)
    get root_url
    assert_select ".account-setup", 0

    post game_saves_url, params: { game_save: { name: "Second save" } }
    assert_equal "Second save", users(:one).reload.open_save.name
    get root_url
    assert_select ".account-setup", 0
  end

  test "an account made with Discord gets it too" do
    user = User.new_from_login(provider: "discord", uid: "42", name: "Fern", email_address: "fern@example.com", terms: "1")
    user.save!
    assert_equal AccountSetup::SETUP_STEPS, user.setup_left
  end

  private

  def sign_up
    post registration_url, params: { user: { name: "Fern", email_address: "new@example.com",
                                             password: "password123", password_confirmation: "password123", terms: "1" } }
  end

  def new_user = User.find_by!(email_address: "new@example.com")
end
