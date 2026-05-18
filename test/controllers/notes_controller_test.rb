require "test_helper"

class NotesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:glen)
    sign_in_as @user
  end

  test "GET / renders notes index" do
    get root_path
    assert_response :success
    assert_select "form[action=?]", notes_path # composer present
    assert_select "#unpinned-notes"
  end

  test "GET / requires authentication" do
    sign_out
    get root_path
    assert_redirected_to new_session_path
  end

  test "POST /notes creates a note scoped to current_user" do
    assert_difference -> { @user.notes.count }, 1 do
      post notes_path, params: { note: { title: "fresh", body: "hello" } },
                       headers: { "Accept" => "text/vnd.turbo-stream.html" }
    end
    assert_response :success
    note = @user.notes.order(:created_at).last
    assert_equal "fresh", note.title
    assert_equal "hello", note.body
  end

  test "POST /notes responds with turbo_stream prepending to #unpinned-notes" do
    post notes_path, params: { note: { title: "fresh", body: "hello" } },
                     headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_equal "text/vnd.turbo-stream.html; charset=utf-8", response.media_type + "; charset=utf-8"
    assert_match %r{<turbo-stream action="prepend" target="unpinned-notes">}, response.body
    assert_match %r{<turbo-stream action="replace" target="new_note">}, response.body
  end

  test "POST /notes with empty title and body re-renders the composer with 422" do
    assert_no_difference -> { Note.count } do
      post notes_path, params: { note: { title: "", body: "" } },
                       headers: { "Accept" => "text/vnd.turbo-stream.html" }
    end
    assert_response :unprocessable_content
    assert_match %r{<turbo-stream action="replace" target="new_note">}, response.body
  end

  test "GET /notes/:id/edit returns the form inside the note's turbo-frame" do
    note = notes(:glen_grocery)
    get edit_note_path(note)
    assert_response :success
    assert_select "turbo-frame##{ActionView::RecordIdentifier.dom_id(note)}"
    assert_select "form[action=?]", note_path(note)
  end

  test "PATCH /notes/:id updates body and returns replace stream" do
    note = notes(:glen_grocery)
    patch note_path(note),
          params: { note: { title: note.title, body: "freshly updated" } },
          headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_equal "freshly updated", note.reload.body
    assert_match %r{<turbo-stream action="replace" target="#{ActionView::RecordIdentifier.dom_id(note)}">}, response.body
  end

  test "PATCH /notes/:id with empty title+body destroys the note and returns a remove stream" do
    note = notes(:glen_body_only)
    assert_difference -> { Note.count }, -1 do
      patch note_path(note),
            params: { note: { title: "", body: "" } },
            headers: { "Accept" => "text/vnd.turbo-stream.html" }
    end
    assert_response :success
    assert_match %r{<turbo-stream action="remove" target="#{ActionView::RecordIdentifier.dom_id(note)}">}, response.body
  end

  test "PATCH /notes/:id cannot update another user's note" do
    other = notes(:mira_secret)
    original_body = other.body
    patch note_path(other),
          params: { note: { body: "hijack" } },
          headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :not_found
    assert_equal original_body, other.reload.body
  end

  test "DELETE /notes/:id returns a remove turbo_stream" do
    note = notes(:glen_grocery)
    assert_difference -> { Note.count }, -1 do
      delete note_path(note),
             headers: { "Accept" => "text/vnd.turbo-stream.html" }
    end
    assert_response :success
    assert_match %r{<turbo-stream action="remove" target="#{ActionView::RecordIdentifier.dom_id(note)}">}, response.body
  end
end
