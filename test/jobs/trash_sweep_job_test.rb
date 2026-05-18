require "test_helper"

class TrashSweepJobTest < ActiveJob::TestCase
  setup { @user = users(:glen) }

  test "deletes notes with deleted_at older than 7 days" do
    stale = @user.notes.create!(title: "stale", body: "old", deleted_at: 10.days.ago)

    assert_difference -> { Note.count }, -1 do
      TrashSweepJob.perform_now
    end
    assert_nil Note.find_by(id: stale.id)
  end

  test "leaves notes with deleted_at newer than 7 days" do
    fresh = @user.notes.create!(title: "fresh", body: "recent", deleted_at: 1.day.ago)

    assert_no_difference -> { Note.where(id: fresh.id).count } do
      TrashSweepJob.perform_now
    end
  end

  test "leaves active and archived notes untouched" do
    active   = notes(:glen_grocery)
    archived = notes(:glen_old_meeting_archived)

    TrashSweepJob.perform_now

    assert Note.exists?(active.id)
    assert Note.exists?(archived.id)
  end
end
