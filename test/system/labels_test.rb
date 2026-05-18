require "application_system_test_case"

class LabelsTest < ApplicationSystemTestCase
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

  test "user adds a label to a note via the form and the label persists" do
    note = notes(:glen_grocery)
    visit edit_note_path(note)

    fill_in "Labels (comma-separated)", with: "shopping"
    click_button "Save"

    assert_includes note.reload.label_list, "shopping"
  end

  test "labels appear in the sidebar" do
    notes(:glen_grocery).tap { |n| n.label_list.add("trip"); n.save! }
    visit root_path

    within ".app-sidebar" do
      assert_link "trip", href: label_path(name: "trip")
    end
  end

  test "user clicks a sidebar label and sees only notes with that label" do
    notes(:glen_grocery).tap { |n| n.label_list.add("trip"); n.save! }
    visit root_path

    within ".app-sidebar" do
      click_link "trip"
    end

    assert_text "Label:"
    assert_text notes(:glen_grocery).title
    assert_no_text notes(:glen_body_only).body
  end

  test "user renames a label from /settings/labels and the label updates on affected notes" do
    notes(:glen_grocery).tap { |n| n.label_list.add("shopping"); n.save! }
    visit settings_labels_path

    within "#" + ActionView::RecordIdentifier.dom_id(@user.labels_in_use.find_by(name: "shopping"), :row) do
      fill_in "tag[name]", with: "groceries", currently_with: "shopping"
      click_button "Rename"
    end

    assert_includes notes(:glen_grocery).reload.label_list, "groceries"
  end

  test "deleting a label requires confirmation and removes only the tagging" do
    n = notes(:glen_grocery).tap { |x| x.label_list.add("temp"); x.save! }
    visit settings_labels_path

    within "#" + ActionView::RecordIdentifier.dom_id(@user.labels_in_use.find_by(name: "temp"), :row) do
      click_button "Delete"
    end

    assert_text "1 note will lose this label"
    click_button "Yes, delete the label"

    assert Note.exists?(n.id)
    assert_empty n.reload.label_list
    assert_not_includes @user.labels_in_use.pluck(:name), "temp"
  end
end
