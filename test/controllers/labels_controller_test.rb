require "test_helper"

class LabelsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:glen)
    sign_in_as @user
    @tagged = notes(:glen_grocery).tap { |n| n.label_list.add("shopping"); n.save! }
    @archived = notes(:glen_old_meeting_archived).tap { |n| n.label_list.add("shopping"); n.save! }
    @trashed = notes(:glen_trashed_draft).tap { |n| n.label_list.add("shopping"); n.save! }
  end

  test "GET /labels/:name shows active notes with that label" do
    get label_path(name: "shopping")
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@tagged)}"
  end

  test "GET /labels/:name excludes archived and trashed notes" do
    get label_path(name: "shopping")
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@archived)}", false
    assert_select "##{ActionView::RecordIdentifier.dom_id(@trashed)}", false
  end

  test "GET /labels/:name 404s for unknown label" do
    get label_path(name: "neverused")
    assert_response :not_found
  end

  test "GET /labels/:name 404s for label not owned by current user" do
    notes(:mira_secret).update!(user: users(:mira))
    notes(:mira_secret).label_list.add("mira-only")
    notes(:mira_secret).save!

    get label_path(name: "mira-only")
    assert_response :not_found
  end

  test "label name with space works (URL-encoded)" do
    @tagged.label_list.add("two words")
    @tagged.save!

    get label_path(name: "two words")
    assert_response :success
  end
end
