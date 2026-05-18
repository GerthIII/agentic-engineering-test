require "application_system_test_case"

class SearchTest < ApplicationSystemTestCase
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

  test "user types a query and submits — results page lists matching notes" do
    visit root_path
    fill_in "Search notes", with: "milk"
    click_button "Search"

    assert_text "Results for"
    assert_text notes(:glen_grocery).title
  end

  test "searching from /archive scopes results to archived notes" do
    notes(:glen_old_meeting_archived).update!(body: "unique-archive-token")
    visit archive_path

    fill_in "Search notes", with: "unique-archive-token"
    click_button "Search"

    assert_text "in archive"
    assert_text notes(:glen_old_meeting_archived).title
  end
end
