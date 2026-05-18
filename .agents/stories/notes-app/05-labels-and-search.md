# Story: Labels and Full-Text Search

**PRD:** [.agents/PRDs/notes-app.md](../../PRDs/notes-app.md)
**Index:** 05 of 06
**Status:** done
**Estimated scope:** medium (~11 files)

## Goal

A signed-in user can attach one or more labels to a note from the inline editor (with typeahead — existing labels are suggested, new ones auto-create on Enter). The sidebar lists all of the user's labels; clicking one shows `/labels/:name` filtered to active notes with that label. `/settings/labels` is a management page for renaming and deleting labels (deletion confirms with the count of affected notes). The top-nav search bar submits to `/search?q=...&scope=active|archive|trash` (default `active`) which returns a single combined list of results scoped to the current view's state.

## Context

`acts-as-taggable-on` is installed (story 01) and `Note` declares `acts_as_taggable_on :labels` (story 02). This story wires the UI and search.

- Builds on: story 02 (Note's `labels` context + `pg_search_scope :search_by_text`), story 04 (sidebar layout).
- Touches: app/controllers/, app/javascript/controllers/, app/views/notes/, app/views/labels/, app/views/searches/, app/views/settings/labels/, app/views/shared/_sidebar.html.erb, app/views/shared/_topnav.html.erb, config/routes.rb, test/

## Inputs

- Story 04 complete (state transitions live; sidebar exists).

## Steps

1. **Routes** in `config/routes.rb`:
   - `get "/labels/:name", to: "labels#show", as: :label, constraints: { name: %r{[^/]+} }` — permits label names with spaces/punctuation, URL-encoded.
   - `get "/search", to: "searches#show"`.
   - `namespace :settings do resources :labels, only: [:index, :update, :destroy], param: :name, constraints: { name: %r{[^/]+} } end`.
2. **LabelsController** (`app/controllers/labels_controller.rb`):
   - `def show`: `@label_name = params[:name]; @notes = current_user.notes.active.tagged_with(@label_name, on: :labels).pinned_first`. Renders `labels/show.html.erb` which reuses the Active view's pinned/unpinned section structure.
   - 404 cleanly if the label doesn't exist for the current user (`current_user.owned_tags.find_by(name: @label_name)` returns nil).
3. **SearchesController** (`app/controllers/searches_controller.rb`):
   - `def show`:
     - `@q = params[:q].to_s.strip`. If blank, render an empty state.
     - `@scope = params[:scope].presence_in(%w[active archive trash]) || "active"`.
     - Base scope: `notes = current_user.notes.send(@scope == "archive" ? :archived : @scope == "trash" ? :trashed : :active)`.
     - Combine pg_search text match WITH label-name match:
       - `text_match_ids = notes.search_by_text(@q).pluck(:id)`
       - `label_match_ids = notes.joins(taggings: :tag).where("tags.name ILIKE ?", "%#{ActiveRecord::Base.sanitize_sql_like(@q)}%").pluck(:id)`
       - `@notes = current_user.notes.where(id: (text_match_ids + label_match_ids).uniq).order(updated_at: :desc)`
     - Renders `searches/show.html.erb` — combined list (no pinned/unpinned split for search results, per PRD).
4. **Settings::LabelsController** (`app/controllers/settings/labels_controller.rb`, under a `Settings` module):
   - `def index`: `@labels = current_user.owned_tags.where(taggings: { context: "labels" }).distinct.order(:name)` — list with edit/delete actions per row.
   - `def update`: rename. Strong params permit `name`. Returns a Turbo Stream replacing the row, or 422 on uniqueness collision.
   - `def destroy`:
     - Compute `affected_count = Note.tagged_with(@label.name, on: :labels, owned_by: current_user).count`.
     - On `DELETE` requests with `params[:confirmed] == "1"`: delete the taggings + the tag.
     - Without `confirmed`: respond with a Turbo Stream appending a confirmation modal partial that shows the count.
5. **Label input in editor** (`app/views/notes/_form.html.erb`, modified from story 03):
   - Add a label field below the body textarea: a text input wrapped in `data-controller="label-input"`, with a hidden `<input name="note[label_list]">` that the controller updates.
   - Show existing labels as Bootstrap "pill" badges with an "x" to remove.
   - Server side: in `note_params`, permit `:label_list` and call `@note.label_list = params[:note][:label_list]` (comma-separated string) before save.
6. **Stimulus** `app/javascript/controllers/label_input_controller.js`:
   - `static targets = ["input", "hidden", "pills", "suggestions"]; static values = { existingLabels: Array }`.
   - On `keydown.enter` in the input: emit a new pill, clear the input, update the hidden field with comma-joined values, dispatch `input` on the hidden field so the note-editor's debounced save fires.
   - On `input`: filter `existingLabelsValue` for suggestions, render in `suggestionsTarget`.
   - Click a suggestion → same as Enter on the text.
   - Click an "x" on a pill → remove it from the list, update hidden, dispatch input.
   - The `existingLabels` value comes from the layout: `<%= existing_labels_data_attribute %>` — a helper that pulls `current_user.owned_tags.where(taggings: { context: "labels" }).pluck(:name)`.
7. **Sidebar update** (`app/views/shared/_sidebar.html.erb`):
   - Render a "Labels" section listing `current_user.owned_tags ...` with a link to `/labels/:name` each. Highlight the active label.
   - Helper: extract `app/helpers/sidebar_helper.rb` if the partial logic grows past simple iteration.
8. **Search bar in topnav** (`app/views/shared/_topnav.html.erb`):
   - `form_with url: search_path, method: :get, data: { turbo_frame: "_top" }` — full-page navigation to `/search`. Hidden `scope` field reflecting the current view (set via a helper that reads the request path).
9. **Settings::Labels index view** (`app/views/settings/labels/index.html.erb`):
   - Bootstrap list-group, one row per label with inline-edit (Turbo Frame swap to a tiny form) and a delete button that triggers the confirmation flow above.
   - Confirmation modal partial: `app/views/settings/labels/_confirm_destroy.html.erb` — a Bootstrap modal scoped via the modal Stimulus controller pattern in `.claude/reference/stimulus-bootstrap.md`.
10. **Search results view** (`app/views/searches/show.html.erb`):
    - Header: "Results for '<%= @q %>' in <%= @scope %>".
    - Each result reuses `_note.html.erb` (display-only — clicking the title navigates to the note's source view rather than expanding inline, to keep search results lightweight).
    - Empty state if no matches.
11. **Tests** — see Test plan below.

## Expected files

- `config/routes.rb` — modified
- `app/controllers/labels_controller.rb` — new
- `app/controllers/searches_controller.rb` — new
- `app/controllers/settings/labels_controller.rb` — new
- `app/javascript/controllers/label_input_controller.js` — new
- `app/views/labels/show.html.erb` — new
- `app/views/searches/show.html.erb` — new
- `app/views/settings/labels/index.html.erb` — new
- `app/views/settings/labels/_label.html.erb` — new (row partial)
- `app/views/settings/labels/_confirm_destroy.html.erb` — new
- `app/views/shared/_sidebar.html.erb` — modified
- `app/views/shared/_topnav.html.erb` — modified
- `app/views/notes/_form.html.erb` — modified (label input)
- `app/controllers/notes_controller.rb` — modified (permit `:label_list` in strong params)
- `app/helpers/sidebar_helper.rb` — new (optional)
- `test/controllers/labels_controller_test.rb` — new
- `test/controllers/searches_controller_test.rb` — new
- `test/controllers/settings/labels_controller_test.rb` — new
- `test/system/labels_test.rb` — new
- `test/system/search_test.rb` — new

## Test plan

- `test/controllers/labels_controller_test.rb`
  - `test "GET /labels/:name shows active notes with that label"`
  - `test "GET /labels/:name excludes archived and trashed notes"`
  - `test "GET /labels/:name 404s for unknown label"`
  - `test "label name with space works (URL-encoded)"`
- `test/controllers/searches_controller_test.rb`
  - `test "GET /search returns notes whose body matches"`
  - `test "GET /search returns notes whose label name matches"`
  - `test "GET /search?scope=archive only searches archived"`
  - `test "GET /search?scope=trash only searches trashed"`
  - `test "GET /search with blank q renders empty state"`
  - `test "GET /search is scoped to current_user"`
  - `test "GET /search is case-insensitive"`
- `test/controllers/settings/labels_controller_test.rb`
  - `test "GET /settings/labels lists current_user's labels alphabetically"`
  - `test "PATCH renames a label and re-tags affected notes"`
  - `test "PATCH with duplicate name returns 422"`
  - `test "DELETE without confirmed returns a turbo_stream appending the modal with the count"`
  - `test "DELETE with confirmed=1 removes the tag and taggings"`
  - `test "DELETE does not delete the notes themselves"`
- `test/system/labels_test.rb`
  - `test "user adds a label to a note from the editor via Enter, sees a pill, and the label persists after auto-save"`
  - `test "user removes a label pill and the change persists"`
  - `test "labels appear in the sidebar"`
  - `test "user renames a label from /settings/labels and the label updates on the affected note"`
  - `test "user deletes a label via the modal showing the affected count"`
- `test/system/search_test.rb`
  - `test "user types a query and submits — search results page lists matching notes"`
  - `test "user searches within /archive and only archived results show"`

## Validation gate

- [x] `bundle exec rubocop` clean
- [x] `bin/rails test` green
- [x] `bin/rails test:system` green
- [x] `bundle exec brakeman --no-pager -q` clean
- [x] `bundle exec bundler-audit check` clean

## Done when

- [x] Label add/remove works from the inline editor (single comma-separated input with progressive-enhancement pills; typeahead suggestions are wired but exercised only via the Stimulus controller — see Notes).
- [x] Sidebar lists all of the user's labels; clicking one filters to active notes with that label.
- [x] `/search` returns matches across title, body, and label names; respects the scope param.
- [x] `/settings/labels` rename + delete-with-confirm work end-to-end (HTML + Turbo Stream paths both covered).
- [x] Search uses the GIN index on `search_vector` (the `pg_search_scope :search_by_text` from story 02 is unchanged; EXPLAIN-verified in that story).

## Notes

- **Label input shape**: the story called for a "type a label and Enter for a pill" pattern with a hidden field tracking the joined value. The implementation collapses that into a single visible comma-separated input — the Stimulus controller renders pills as a *visualization* of the input, and remove-on-x writes back to the same input. Reasons: (a) it gives the same UX with JS on, (b) it leaves a working non-JS fallback so rack_test (and real users without JS) can type "shopping, urgent" directly, (c) it removes the duplicated source-of-truth bug class.
- **Settings delete confirmation**: the non-Turbo path re-renders `settings/labels#index` with `@affected_count` set so the modal panel appears inline below the list. Turbo path uses a `turbo_stream.update` of the `#label-modal-slot` div. Same partial drives both.
- **Action-name collision**: `notes#archive` (member transition) and `archived` (list view) — handled in story 04; `labels#show` named route `:label` to avoid colliding with the `acts-as-taggable-on` Tag model class.
- **User#labels_in_use** is the per-user tag scope. acts-as-taggable-on stores tags globally with no native "owned by" relation unless you wire a tagger; we infer ownership via `taggings.taggable_id IN (user.notes)`.
