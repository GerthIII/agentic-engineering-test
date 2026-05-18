require "test_helper"

class SearchesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:glen)
    sign_in_as @user
  end

  test "GET /search returns notes whose body matches" do
    get search_path, params: { q: "milk" }
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(notes(:glen_grocery))}"
  end

  test "GET /search returns notes whose label name matches" do
    notes(:glen_body_only).label_list.add("trip-ideas")
    notes(:glen_body_only).save!

    get search_path, params: { q: "trip-ideas" }
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(notes(:glen_body_only))}"
  end

  test "GET /search?scope=archive only searches archived" do
    notes(:glen_old_meeting_archived).update!(body: "needle in archive")
    get search_path, params: { q: "needle", scope: "archive" }
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(notes(:glen_old_meeting_archived))}"
    assert_select "##{ActionView::RecordIdentifier.dom_id(notes(:glen_grocery))}", false
  end

  test "GET /search?scope=trash only searches trashed" do
    notes(:glen_trashed_draft).update!(body: "needle in trash")
    get search_path, params: { q: "needle", scope: "trash" }
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(notes(:glen_trashed_draft))}"
  end

  test "GET /search with blank q renders empty state" do
    get search_path, params: { q: "" }
    assert_response :success
    assert_select ".empty-state"
  end

  test "GET /search is scoped to current_user" do
    notes(:mira_secret).update!(body: "uniqueterm")
    get search_path, params: { q: "uniqueterm" }
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(notes(:mira_secret))}", false
  end

  test "GET /search is case-insensitive" do
    get search_path, params: { q: "MILK" }
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(notes(:glen_grocery))}"
  end

  test "GET /search ignores unknown scopes and falls back to active" do
    get search_path, params: { q: "milk", scope: "nonsense" }
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(notes(:glen_grocery))}"
  end
end
