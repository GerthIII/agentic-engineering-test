require "test_helper"

class SettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:glen)
    sign_in_as @user
  end

  test "GET /settings shows theme picker, password form, export, danger zone" do
    get settings_path
    assert_response :success
    body = response.body
    assert_match "Theme", body
    assert_match "Password", body
    assert_match "Export your notes", body
    assert_match "Delete account", body
    # Theme picker presents all 7 presets.
    %w[auto light dark sepia ocean forest rose].each do |preset|
      assert_match preset, body
    end
  end

  test "PATCH /settings/theme updates user.theme and sets cookie" do
    patch theme_settings_path, params: { theme: "ocean" }
    assert_redirected_to settings_path
    assert_equal "ocean", @user.reload.theme
    assert_equal "ocean", cookies[:theme]
  end

  test "PATCH /settings/theme with invalid value returns 422" do
    patch theme_settings_path, params: { theme: "neon-banana" }
    assert_response :unprocessable_content
    assert_equal "auto", @user.reload.theme
  end

  test "PATCH /settings/password with correct current password succeeds" do
    patch password_settings_path, params: {
      current_password: "password",
      password: "new-stronger-pass",
      password_confirmation: "new-stronger-pass"
    }
    assert_redirected_to settings_path
    assert @user.reload.authenticate("new-stronger-pass")
  end

  test "PATCH /settings/password with wrong current password returns 422" do
    patch password_settings_path, params: {
      current_password: "wrong-password",
      password: "doesnt-matter",
      password_confirmation: "doesnt-matter"
    }
    assert_response :unprocessable_content
    assert @user.reload.authenticate("password")
  end

  test "PATCH /settings/password invalidates other sessions" do
    current_session = Current.session
    other_session   = @user.sessions.create!(user_agent: "ua", ip_address: "1.2.3.4")

    patch password_settings_path, params: {
      current_password: "password",
      password: "another-pass-please",
      password_confirmation: "another-pass-please"
    }

    assert_redirected_to settings_path
    assert Session.exists?(current_session.id), "current session should be preserved"
    assert_not Session.exists?(other_session.id), "other session should be destroyed"
  end

  test "GET /settings/export returns JSON with all non-trashed notes" do
    get export_settings_path
    assert_response :success
    assert_includes response.headers["Content-Disposition"].to_s, "attachment"
    assert_includes response.headers["Content-Disposition"].to_s, "notes-export-"
    payload = JSON.parse(response.body)
    assert_equal @user.email_address, payload["user_email"]
    titles = payload["notes"].map { |n| n["title"] }
    assert_includes titles, "Grocery list"
    assert_includes titles, "Sunday recipe"
    assert_includes titles, "Q1 standup notes"
  end

  test "GET /settings/export omits trashed notes" do
    get export_settings_path
    payload = JSON.parse(response.body)
    titles = payload["notes"].map { |n| n["title"] }
    assert_not_includes titles, "Draft to discard"
  end

  test "DELETE /settings/destroy_account with matching email deletes user and notes" do
    note_ids = @user.notes.pluck(:id)

    delete destroy_account_settings_path, params: { confirm_email: @user.email_address }

    assert_redirected_to sign_up_path
    assert_not User.exists?(@user.id)
    assert_equal 0, Note.where(id: note_ids).count
  end

  test "DELETE /settings/destroy_account with mismatched email returns 422" do
    delete destroy_account_settings_path, params: { confirm_email: "wrong@example.com" }
    assert_response :unprocessable_content
    assert User.exists?(@user.id)
  end
end
