require "test_helper"

class Notes::TasksControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:glen)
    sign_in_as @user
    @note = @user.notes.create!(title: "t", body: "- [ ] alpha\n- [ ] bravo")
  end

  test "PATCH toggles the Nth task and morphs the card via turbo_stream" do
    patch note_task_path(note_id: @note.id, id: 0),
          headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_equal "- [x] alpha\n- [ ] bravo", @note.reload.body
    assert_match %r{<turbo-stream action="replace" target="#{ActionView::RecordIdentifier.dom_id(@note)}">}, response.body
  end

  test "rejects out-of-range index with 422" do
    patch note_task_path(note_id: @note.id, id: 99),
          headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :unprocessable_content
    assert_equal "- [ ] alpha\n- [ ] bravo", @note.reload.body
  end

  test "rejects negative index with 422" do
    patch note_task_path(note_id: @note.id, id: -1),
          headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :unprocessable_content
  end

  test "cannot toggle another user's note" do
    other = notes(:mira_secret)
    patch note_task_path(note_id: other.id, id: 0),
          headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :not_found
  end
end
