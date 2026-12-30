# "Skip this" on the dashboard's "Make it yours" card
class AccountSetupsController < ApplicationController
  def destroy
    Current.user.finish_setup(*AccountSetup::SETUP_STEPS)
    redirect_to root_path, notice: "Skipped. You can change these any time in Account settings.", status: :see_other
  end
end
