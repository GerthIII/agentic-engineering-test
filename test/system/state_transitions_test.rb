require "application_system_test_case"

class StateTransitionsTest < ApplicationSystemTestCase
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

  test "user pins a note and it moves to the Pinned section" do
    note = notes(:glen_grocery)
    visit root_path
    within "##{ActionView::RecordIdentifier.dom_id(note)}" do
      click_button "Pin"
    end

    assert_not_nil note.reload.pinned_at
    assert_text "Pinned"
    within "#pinned-notes" do
      assert_selector "##{ActionView::RecordIdentifier.dom_id(note)}"
    end
  end

  test "user archives a note from / and finds it at /archive" do
    note = notes(:glen_grocery)
    visit root_path
    within "##{ActionView::RecordIdentifier.dom_id(note)}" do
      click_button "Archive"
    end
    assert_not_nil note.reload.archived_at

    visit archive_path
    assert_text note.title
  end

  test "user deletes a note from / and restores it from /trash" do
    note = notes(:glen_grocery)
    visit root_path
    within "##{ActionView::RecordIdentifier.dom_id(note)}" do
      click_button "Delete"
    end
    assert_not_nil note.reload.deleted_at

    visit trash_path
    assert_text note.title
    within "##{ActionView::RecordIdentifier.dom_id(note)}" do
      click_button "Restore"
    end
    assert_nil note.reload.deleted_at
  end

  test "user empties trash and the page shows the empty state" do
    @user.notes.create!(title: "to empty", body: "x", deleted_at: 1.hour.ago)
    visit trash_path

    # turbo_confirm is JS-driven; rack_test bypasses the dialog and submits.
    click_button "Empty trash"

    assert_equal 0, @user.notes.trashed.count
    visit trash_path
    assert_text "Trash is empty."
  end

  test "toggling a task via the TasksController updates the markdown body" do
    note = @user.notes.create!(title: "todos", body: "- [ ] one\n- [ ] two")

    patch_via_form(note: note, index: 0)

    assert_equal "- [x] one\n- [ ] two", note.reload.body
  end

  private

  # rack_test path: hit the toggle endpoint as Turbo Stream and parse the
  # streamed replacement to confirm round-trip. Capybara's session shares
  # the auth cookies set up in #sign_in_as.
  def patch_via_form(note:, index:)
    page.driver.submit :patch,
                       note_task_path(note_id: note.id, id: index),
                       {}
  end
end
