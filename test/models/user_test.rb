require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "theme defaults to 'auto'" do
    user = User.create!(
      email_address: "theme-default@example.com",
      password: "supersecret",
      password_confirmation: "supersecret"
    )
    assert_equal "auto", user.theme
  end

  test "theme rejects values outside the preset list" do
    user = User.create!(
      email_address: "theme-bad@example.com",
      password: "supersecret",
      password_confirmation: "supersecret"
    )

    assert_raises ActiveRecord::StatementInvalid do
      user.update_column(:theme, "neon")
    end
  end
end
