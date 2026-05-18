require "test_helper"

class Notes::ToggleTaskTest < ActiveSupport::TestCase
  setup { @user = users(:glen) }

  def build_note(body)
    @user.notes.create!(title: "test", body: body)
  end

  test "toggles unchecked to checked at given index" do
    note = build_note("- [ ] a\n- [ ] b")
    Notes::ToggleTask.new(note: note, index: 0).call
    assert_equal "- [x] a\n- [ ] b", note.reload.body
  end

  test "toggles checked to unchecked" do
    note = build_note("- [x] a")
    Notes::ToggleTask.new(note: note, index: 0).call
    assert_equal "- [ ] a", note.reload.body
  end

  test "handles nested indentation" do
    note = build_note("  - [ ] indented")
    Notes::ToggleTask.new(note: note, index: 0).call
    assert_equal "  - [x] indented", note.reload.body
  end

  test "handles asterisk and plus bullets" do
    note = build_note("* [ ] a\n+ [ ] b")
    Notes::ToggleTask.new(note: note, index: 0).call
    assert_equal "* [x] a\n+ [ ] b", note.reload.body

    Notes::ToggleTask.new(note: note, index: 1).call
    assert_equal "* [x] a\n+ [x] b", note.reload.body
  end

  test "handles ordered task lists" do
    note = build_note("1. [ ] first\n2. [ ] second")
    Notes::ToggleTask.new(note: note, index: 1).call
    assert_equal "1. [ ] first\n2. [x] second", note.reload.body
  end

  test "skips non-task list lines in counting" do
    note = build_note("intro prose\n- [ ] first task\nmore prose\n- [ ] second task")
    Notes::ToggleTask.new(note: note, index: 1).call
    assert_equal "intro prose\n- [ ] first task\nmore prose\n- [x] second task", note.reload.body
  end

  test "raises ArgumentError on out-of-range index" do
    note = build_note("- [ ] only one")
    assert_raises(ArgumentError) { Notes::ToggleTask.new(note: note, index: 5).call }
  end

  test "raises ArgumentError on negative index" do
    note = build_note("- [ ] only one")
    assert_raises(ArgumentError) { Notes::ToggleTask.new(note: note, index: -1).call }
  end

  test "leaves text before and after the task list untouched" do
    body = "header\n\n- [ ] task\n\nfooter line"
    note = build_note(body)
    Notes::ToggleTask.new(note: note, index: 0).call
    assert_equal "header\n\n- [x] task\n\nfooter line", note.reload.body
  end
end
