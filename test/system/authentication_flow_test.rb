require "application_system_test_case"

class AuthenticationFlowTest < ApplicationSystemTestCase
  test "user can sign up, see empty notes page, sign out, sign in again" do
    visit sign_up_path

    fill_in "Email", with: "newcomer@example.com"
    fill_in "Password", with: "supersecret"
    fill_in "Confirm password", with: "supersecret"
    click_button "Sign up"

    assert_current_path root_path
    assert_text "No notes yet."
    assert_text "Quill"

    click_button "Sign out"

    assert_current_path new_session_path

    fill_in "Email", with: "newcomer@example.com"
    fill_in "Password", with: "supersecret"
    click_button "Sign in"

    assert_current_path root_path
    assert_text "No notes yet."
  end

  test "unauthenticated visit to / redirects to /sign_in" do
    visit root_path
    assert_current_path new_session_path
  end
end
