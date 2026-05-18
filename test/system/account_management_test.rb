require "application_system_test_case"

class AccountManagementTest < ApplicationSystemTestCase
  setup do
    @user = users(:glen)
    sign_in_as @user
  end

  def sign_in_as(user)
    visit sign_in_path
    fill_in "Email", with: user.email_address
    fill_in "Password", with: "password"
    click_button "Sign in"
  end

  test "user changes password and is still signed in" do
    visit settings_path

    within "#password-section" do
      fill_in "Current password",      with: "password"
      fill_in "New password",          with: "rotated-passw0rd"
      fill_in "Confirm new password",  with: "rotated-passw0rd"
      click_button "Update password"
    end

    assert_current_path settings_path
    assert_text "Password updated"
    # Still signed in — visiting a protected page does not bounce to /sign_in.
    visit root_path
    assert_current_path root_path
    assert @user.reload.authenticate("rotated-passw0rd")
  end

  test "user exports notes and the download contains the expected JSON" do
    visit settings_path
    click_link "Download my notes (JSON)"

    payload = JSON.parse(page.body)
    assert_equal @user.email_address, payload["user_email"]
    titles = payload["notes"].map { |n| n["title"] }
    assert_includes titles, "Grocery list"
    assert_not_includes titles, "Draft to discard"
  end

  test "user types their email and confirms account deletion — redirected to /sign_up with all notes deleted" do
    note_ids = @user.notes.pluck(:id)

    visit settings_path

    within "#danger-zone" do
      fill_in "Type your email to confirm", with: @user.email_address
      click_button "Delete my account"
    end

    assert_current_path sign_up_path
    assert_not User.exists?(@user.id)
    assert_equal 0, Note.where(id: note_ids).count
  end
end
