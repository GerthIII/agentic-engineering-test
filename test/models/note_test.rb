require "test_helper"

class NoteTest < ActiveSupport::TestCase
  setup do
    @glen = users(:glen)
    @mira = users(:mira)
  end

  test "valid with title only" do
    note = Note.new(user: @glen, title: "Just a title")
    assert note.valid?
  end

  test "valid with body only" do
    note = Note.new(user: @glen, body: "Just a body")
    assert note.valid?
  end

  test "invalid when both title and body are blank" do
    note = Note.new(user: @glen, title: "", body: "")
    assert_not note.valid?
    assert_includes note.errors[:base].join, "title or body"
  end

  test "belongs to a user" do
    note = notes(:glen_grocery)
    assert_equal @glen, note.user
  end

  test "scope :active excludes archived and trashed" do
    actives = @glen.notes.active
    assert_includes actives, notes(:glen_grocery)
    assert_includes actives, notes(:glen_recipe_pinned)
    assert_includes actives, notes(:glen_body_only)
    assert_not_includes actives, notes(:glen_old_meeting_archived)
    assert_not_includes actives, notes(:glen_trashed_draft)
  end

  test "scope :archived returns only archived non-trashed" do
    archived = @glen.notes.archived
    assert_includes archived, notes(:glen_old_meeting_archived)
    assert_not_includes archived, notes(:glen_grocery)
    assert_not_includes archived, notes(:glen_trashed_draft)
  end

  test "scope :trashed returns only soft-deleted" do
    trashed = @glen.notes.trashed
    assert_includes trashed, notes(:glen_trashed_draft)
    assert_not_includes trashed, notes(:glen_grocery)
    assert_not_includes trashed, notes(:glen_old_meeting_archived)
  end

  test "scope :pinned returns only pinned" do
    pinned = @glen.notes.pinned
    assert_includes pinned, notes(:glen_recipe_pinned)
    assert_not_includes pinned, notes(:glen_grocery)
  end

  test "scope :pinned_first orders pinned ahead of unpinned and most-recent first within each group" do
    ordered = @glen.notes.active.pinned_first.to_a
    pinned_index   = ordered.index(notes(:glen_recipe_pinned))
    grocery_index  = ordered.index(notes(:glen_grocery))
    body_index     = ordered.index(notes(:glen_body_only))

    assert pinned_index < grocery_index, "pinned note should precede unpinned ones"
    assert pinned_index < body_index,    "pinned note should precede unpinned ones"
    assert body_index < grocery_index,   "more recent unpinned should come first"
  end

  test "#pinned? mirrors pinned_at presence" do
    assert notes(:glen_recipe_pinned).pinned?
    assert_not notes(:glen_grocery).pinned?
  end

  test "#archived? mirrors archived_at presence" do
    assert notes(:glen_old_meeting_archived).archived?
    assert_not notes(:glen_grocery).archived?
  end

  test "#trashed? mirrors deleted_at presence" do
    assert notes(:glen_trashed_draft).trashed?
    assert_not notes(:glen_grocery).trashed?
  end

  test "search_by_text matches title tokens" do
    results = @glen.notes.search_by_text("grocery")
    assert_includes results, notes(:glen_grocery)
  end

  test "search_by_text matches body tokens" do
    results = @glen.notes.search_by_text("eggs")
    assert_includes results, notes(:glen_recipe_pinned)
  end

  test "search_by_text is case-insensitive" do
    upper = @glen.notes.search_by_text("GROCERY").to_a
    lower = @glen.notes.search_by_text("grocery").to_a
    assert_equal upper.sort_by(&:id), lower.sort_by(&:id)
    assert_includes lower, notes(:glen_grocery)
  end

  test "search_vector is populated automatically on insert and update" do
    note = Note.create!(user: @glen, title: "tsvector seed", body: "alpha beta")
    note.reload
    assert_not_nil note.search_vector
    assert_match(/alpha/, note.search_vector)

    note.update!(body: "gamma delta")
    note.reload
    assert_match(/gamma/, note.search_vector)
  end

  test "can attach multiple labels" do
    note = notes(:glen_grocery)
    note.label_list.add("shopping", "urgent")
    note.save!
    assert_equal %w[shopping urgent], note.label_list.sort
  end

  test "labels are scoped per the labels context, not generic tags" do
    note = notes(:glen_grocery)
    note.label_list.add("shopping")
    note.save!

    assert_equal [ "shopping" ], note.labels.pluck(:name)
    tagging_contexts = ActsAsTaggableOn::Tagging.where(taggable: note).pluck(:context).uniq
    assert_equal [ "labels" ], tagging_contexts
  end

  test "scope :active for user A does not return user B notes" do
    glen_actives = @glen.notes.active
    assert_not_includes glen_actives, notes(:mira_secret)

    mira_actives = @mira.notes.active
    assert_includes mira_actives, notes(:mira_secret)
    assert_not_includes mira_actives, notes(:glen_grocery)
  end
end
