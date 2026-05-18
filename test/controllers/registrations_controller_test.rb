require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "GET /sign_up renders the form" do
    get sign_up_path
    assert_response :success
    assert_select "form[action=?]", registration_path
    assert_select "input[name='user[email_address]']"
    assert_select "input[name='user[password]']"
    assert_select "input[name='user[password_confirmation]']"
  end

  test "POST /registration creates a user and signs them in" do
    assert_difference "User.count", 1 do
      post registration_path, params: {
        user: {
          email_address: "new@example.com",
          password: "supersecret",
          password_confirmation: "supersecret"
        }
      }
    end

    assert_redirected_to root_path
    assert cookies[:session_id].present?
    assert_equal "auto", User.find_by(email_address: "new@example.com").theme
  end

  test "POST /registration with mismatched confirmation re-renders with 422" do
    assert_no_difference "User.count" do
      post registration_path, params: {
        user: {
          email_address: "mismatch@example.com",
          password: "supersecret",
          password_confirmation: "different"
        }
      }
    end

    assert_response :unprocessable_content
    assert_select "form[action=?]", registration_path
  end

  test "POST /registration with duplicate email re-renders with 422" do
    existing = User.take
    assert_no_difference "User.count" do
      post registration_path, params: {
        user: {
          email_address: existing.email_address,
          password: "supersecret",
          password_confirmation: "supersecret"
        }
      }
    end

    assert_response :unprocessable_content
  end
end
