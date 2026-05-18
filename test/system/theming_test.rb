require "application_system_test_case"

class ThemingTest < ApplicationSystemTestCase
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

  test "user picks 'ocean' theme and the html data-bs-theme reflects it" do
    visit settings_path

    within ".theme-picker" do
      # Each preset is a form whose hidden field is named 'theme'.
      find("button[data-theme-preview='ocean']").click
    end

    assert_current_path settings_path
    assert_equal "ocean", @user.reload.theme
    assert_equal "ocean", page.find("html")["data-bs-theme"]
  end

  test "theme persists across navigation to /archive and back" do
    @user.update!(theme: "forest")

    visit root_path
    assert_equal "forest", page.find("html")["data-bs-theme"]

    visit archive_path
    assert_equal "forest", page.find("html")["data-bs-theme"]

    visit root_path
    assert_equal "forest", page.find("html")["data-bs-theme"]
  end

  test "theme persists across a hard reload" do
    @user.update!(theme: "sepia")

    visit root_path
    assert_equal "sepia", page.find("html")["data-bs-theme"]

    # rack_test treats every `visit` as a fresh request; this stands in for a
    # reload. The cookie + user.theme drive the server-rendered attribute.
    visit root_path
    assert_equal "sepia", page.find("html")["data-bs-theme"]
  end

  # Live OS-toggle following is implemented in theme_controller.js — see
  # connect()/applyTheme(). It relies on window.matchMedia, which rack_test
  # does not execute. Exercised manually in the browser; revisit with a
  # Selenium-driven test once headless Chrome is available in this project.
  test "auto theme is the default for a fresh user" do
    visit settings_path
    assert_equal "auto", @user.reload.theme
  end
end
