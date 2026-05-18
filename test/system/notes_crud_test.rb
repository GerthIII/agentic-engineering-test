require "application_system_test_case"

# Rack_test-driven coverage of the static markup and non-JS form paths.
# JS-driven behavior (debounced auto-save, toolbar selection wrapping, blur-to-close)
# is covered by Stimulus unit tests once a browser-driven harness is available.
class NotesCrudTest < ApplicationSystemTestCase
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

  test "user can write a note in the composer and see it appear" do
    visit root_path
    fill_in "Title", with: "Compose me"
    fill_in "Body",  with: "Some prose body"
    click_button "Add note"

    assert_current_path root_path
    assert_text "Compose me"
    assert_text "Some prose body"
  end

  test "clicking a note opens the inline editor form" do
    visit root_path
    first("a", text: "Edit").click

    assert_selector "form"
    assert_button "Save"
  end

  test "saving an edit returns the user to display mode with the new body" do
    visit root_path
    within "##{ActionView::RecordIdentifier.dom_id(notes(:glen_grocery))}" do
      click_link "Edit"
    end
    fill_in "Body", with: "rewritten body content"
    click_button "Save"

    assert_text "rewritten body content"
  end

  test "GFM task lists render as visible checkboxes in display mode" do
    notes(:glen_grocery).update!(body: "- [ ] one\n- [x] two")
    visit root_path

    within "##{ActionView::RecordIdentifier.dom_id(notes(:glen_grocery))}" do
      assert_selector %(input[type="checkbox"][data-task-index="0"]), visible: :all
      assert_selector %(input[type="checkbox"][data-task-index="1"][checked]), visible: :all
    end
  end

  test "editing a note to empty title and body destroys it" do
    note = notes(:glen_body_only)
    visit root_path
    within "##{ActionView::RecordIdentifier.dom_id(note)}" do
      click_link "Edit"
    end
    fill_in "Title", with: ""
    fill_in "Body",  with: ""
    click_button "Save"

    assert_no_selector "##{ActionView::RecordIdentifier.dom_id(note)}"
    assert_nil Note.find_by(id: note.id)
  end
end
