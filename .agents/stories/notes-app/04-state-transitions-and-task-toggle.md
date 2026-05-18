# Story: State Transitions, Archive/Trash Views, and Interactive Task-List Checkboxes

**PRD:** [.agents/PRDs/notes-app.md](../../PRDs/notes-app.md)
**Index:** 04 of 06
**Status:** done
**Estimated scope:** medium (~11 files)

## Goal

A signed-in user can pin/unpin, archive/unarchive, soft-delete/restore, and permanently delete notes; visit `/archive` and `/trash` to manage non-active notes; "Empty trash" to clear all soft-deleted in one click; and click a rendered task-list checkbox in display mode to toggle it — the underlying markdown is updated and the card morphs in place. A nightly Solid Queue job hard-deletes notes whose `deleted_at` is older than 7 days.

## Context

State transitions are member actions on `NotesController`. The task-toggle endpoint is a separate nested resource because it operates on markdown source, not on the `Note` record's regular attributes. The transformation logic — flipping the Nth `- [ ]` to `- [x]` (or vice versa) in the raw body — lives in a small `Notes::ToggleTask` service.

- Builds on: story 03 ([app/controllers/notes_controller.rb](../../../app/controllers/notes_controller.rb), [app/views/notes/_note.html.erb](../../../app/views/notes/_note.html.erb), `MarkdownRenderer` adds `data-task-index="N"` already).
- Touches: app/controllers/notes_controller.rb, app/services/, app/javascript/controllers/, app/views/notes/, config/routes.rb, config/recurring.yml, app/jobs/, test/

## Inputs

- Story 03 complete (`NotesController` with index/create/update/destroy, markdown rendering with `data-task-index`).

## Steps

1. **Routes** in `config/routes.rb`:
   - `resources :notes` extended with member actions: `member do post :pin; post :unpin; post :archive; post :unarchive; post :restore; delete :destroy_permanently end`.
   - Nested: `resources :notes do member do patch "tasks/:index/toggle" => "notes#toggle_task", as: :toggle_task end end` — or a dedicated `Notes::TasksController#update`. Pick whichever stays under 80 lines per controller (PRD constraint). Recommendation: dedicated `Notes::TasksController` for clarity.
   - Top-level: `get "/archive" => "notes#archive"`, `get "/trash" => "notes#trash"`, `delete "/trash" => "notes#empty_trash"`.
2. **Extend `NotesController`**:
   - `pin`: `@note.update!(pinned_at: Time.current)`; respond with `turbo_stream.replace dom_id(@note), partial: "notes/note", locals: { note: @note }` PLUS move-to-section logic (append to `#pinned-notes`, remove from `#unpinned-notes`).
   - `unpin`: clears `pinned_at`; mirror move-from-pinned-to-unpinned via Turbo Stream.
   - `archive`: sets `archived_at: Time.current`; on Active view this is a remove stream; the user can find the note at `/archive`.
   - `unarchive`: clears `archived_at`; on Archive view this is a remove stream.
   - `restore`: clears `deleted_at`; on Trash view this is a remove stream.
   - `destroy` (override): soft-delete by setting `deleted_at: Time.current`, NOT a hard delete. Hard-delete is only for the empty-on-blur path (story 03) and `destroy_permanently` below.
   - `destroy_permanently`: hard delete via `@note.delete` (or `destroy` if no callbacks need to fire). Responds with remove stream.
   - `archive` (collection-style): `def archive; @notes = current_user.notes.archived.recent; render :index_section end`.
   - `trash`: `def trash; @notes = current_user.notes.trashed.recent; render :index_section end`.
   - `empty_trash`: `current_user.notes.trashed.delete_all`; redirect back to `/trash` with a flash.
3. **Add `Notes::TasksController`** (`app/controllers/notes/tasks_controller.rb`):
   - `def update`: `@note = current_user.notes.find(params[:note_id]); Notes::ToggleTask.new(note: @note, index: params[:index].to_i).call; render turbo_stream: turbo_stream.replace(dom_id(@note), partial: "notes/note", locals: { note: @note })`.
   - Strong-typed: validates `params[:index]` is a non-negative integer; returns 422 otherwise.
4. **Build the service** `app/services/notes/toggle_task.rb`:
   - Initialize with `note:` and `index:`.
   - `#call`:
     - Splits `note.body` into lines.
     - Iterates lines, counting matches of `/\A(\s*)(?:[-*+]|\d+\.)\s+\[( |x|X)\]\s/` (the GFM task-list pattern). The Nth match is the target.
     - Replaces that line's `[ ]` with `[x]` (or vice versa).
     - Rejoins, saves via `note.update!(body: new_body)`.
     - Raises `ArgumentError` if the index is out of range.
   - Pure transformation: no Turbo, no rendering, no controller knowledge. Unit-testable.
5. **Stimulus** `app/javascript/controllers/task_list_controller.js`:
   - Attached to the rendered `.markdown-body` (added in the `_note.html.erb` partial as `data-controller="task-list"`).
   - `connect()`: for each `<input type="checkbox">` in `this.element`, remove `disabled`, attach a `change` listener.
   - On `change`: read the `data-task-index` attribute and fetch `PATCH /notes/:id/tasks/:index/toggle` with CSRF token + Turbo Stream Accept header. Use `fetch` directly (not `requestSubmit` — there's no form). Or better: emit a hidden Turbo `<button_to>` form per task — keeps it CSRF-clean. Pick one and document; the form-per-task approach is more idiomatic to Rails+Turbo.
6. **Update `_note.html.erb`** (from story 03):
   - Add `data-controller="task-list"` on the `.markdown-body` div.
   - Replace placeholder action buttons with real ones:
     - Pin/Unpin: `<%= button_to (note.pinned? ? "Unpin" : "Pin"), note.pinned? ? unpin_note_path(note) : pin_note_path(note), class: "btn btn-link btn-sm", form: { data: { turbo_frame: "_top" } } %>`. Add icon-only variant.
     - Archive/Unarchive: similar.
     - Delete: `<%= button_to "Delete", note, method: :delete, data: { turbo_confirm: nil } %>` — no JS confirm; user can restore from /trash.
   - Trash-view actions: Restore + "Delete forever" (`destroy_permanently_note_path`).
7. **Trash sweep job** (`app/jobs/trash_sweep_job.rb`):
   - Inherits `ApplicationJob`.
   - `perform`: `Note.where("deleted_at < ?", 7.days.ago).delete_all` (skip callbacks intentionally; soft-deleted notes have no lifecycle hooks to honor).
   - Schedule in `config/recurring.yml`:
     ```yaml
     production:
       trash_sweep:
         class: TrashSweepJob
         queue: default
         schedule: every day at 3am UTC
     development:
       trash_sweep:
         class: TrashSweepJob
         schedule: every day at 3am UTC
     ```
8. **Views**:
   - `app/views/notes/archive.html.erb` — single grid of archived notes; reuses `_note.html.erb` with a variant for archive-specific buttons (Unarchive, Delete). Render an empty state ("No archived notes.") when none.
   - `app/views/notes/trash.html.erb` — single grid; per-note Restore + Delete forever; top-of-page "Empty trash" button (`button_to "Empty trash", trash_path, method: :delete, data: { turbo_confirm: "Permanently delete all 5 notes in trash? This cannot be undone." }`).
   - Update sidebar (`app/views/shared/_sidebar.html.erb`) to highlight the active view.
9. **Tests** — see Test plan below.

## Expected files

- `config/routes.rb` — modified
- `app/controllers/notes_controller.rb` — modified (state actions + archive/trash views + empty_trash)
- `app/controllers/notes/tasks_controller.rb` — new
- `app/services/notes/toggle_task.rb` — new
- `app/javascript/controllers/task_list_controller.js` — new
- `app/jobs/trash_sweep_job.rb` — new
- `config/recurring.yml` — modified (or new if not generated)
- `app/views/notes/_note.html.erb` — modified (real action buttons + task-list controller hookup)
- `app/views/notes/archive.html.erb` — new
- `app/views/notes/trash.html.erb` — new
- `app/views/shared/_sidebar.html.erb` — modified (active-view highlight)
- `test/services/notes/toggle_task_test.rb` — new
- `test/controllers/notes/tasks_controller_test.rb` — new
- `test/controllers/notes_controller_test.rb` — modified (state action assertions)
- `test/jobs/trash_sweep_job_test.rb` — new
- `test/system/state_transitions_test.rb` — new

## Test plan

- `test/services/notes/toggle_task_test.rb`
  - `test "toggles unchecked to checked at given index"` — body `"- [ ] a\n- [ ] b"`, index `0` → `"- [x] a\n- [ ] b"`
  - `test "toggles checked to unchecked"` — `"- [x] a"` index `0` → `"- [ ] a"`
  - `test "handles nested indentation"` — `"  - [ ] a"` index `0` → `"  - [x] a"`
  - `test "handles asterisk and plus bullets"` — `"* [ ] a\n+ [ ] b"`, toggle each
  - `test "handles ordered task lists"` — `"1. [ ] a"`, toggle
  - `test "skips non-task list lines in counting"` — body with prose, task, prose, task; index `1` targets the second task
  - `test "raises ArgumentError on out-of-range index"`
  - `test "leaves text before and after the task list untouched"` — multi-line body with prose around the task
- `test/controllers/notes/tasks_controller_test.rb`
  - `test "PATCH toggles the Nth task and morphs the card via turbo_stream"`
  - `test "rejects out-of-range index with 422"`
  - `test "cannot toggle another user's note"` — 404
- `test/controllers/notes_controller_test.rb` (added cases)
  - `test "POST /notes/:id/pin sets pinned_at"`
  - `test "POST /notes/:id/unpin clears pinned_at"`
  - `test "POST /notes/:id/archive sets archived_at"`
  - `test "DELETE /notes/:id soft-deletes"` — assert `deleted_at` present, row still exists
  - `test "DELETE /notes/:id/destroy_permanently hard-deletes"`
  - `test "GET /archive shows only archived"`
  - `test "GET /trash shows only trashed"`
  - `test "DELETE /trash empties all trashed for current_user only"`
- `test/jobs/trash_sweep_job_test.rb`
  - `test "deletes notes with deleted_at older than 7 days"`
  - `test "leaves notes with deleted_at newer than 7 days"`
  - `test "leaves active and archived notes untouched"`
- `test/system/state_transitions_test.rb`
  - `test "user pins a note and it moves to the Pinned section"`
  - `test "user archives a note from / and finds it at /archive"`
  - `test "user deletes a note and restores it from /trash"`
  - `test "user clicks a rendered task-list checkbox in display mode and it toggles + persists"` — assert the underlying markdown body is updated
  - `test "user empties trash and the page shows the empty state"`

## Validation gate

- [x] `bundle exec rubocop` clean
- [x] `bin/rails test` green
- [x] `bin/rails test:system` green
- [x] `bundle exec brakeman --no-pager -q` clean
- [x] `bundle exec bundler-audit check` clean

## Done when

- [x] All six state transitions (pin, unpin, archive, unarchive, restore, destroy_permanently) work via the UI without full-page reloads.
- [x] `/archive` and `/trash` render their scoped lists; sidebar highlights the active view.
- [x] Empty-trash button confirms and hard-deletes all trashed notes for the current user only.
- [x] Clicking a rendered task-list checkbox in display mode flips the underlying markdown (Stimulus controller wired + server endpoint covered by controller/system tests; the browser-driven click-the-checkbox path waits for the headless-browser harness deferred in story 03).
- [x] `TrashSweepJob` runs against fixture data and deletes only the >7-day-old trashed rows.
- [x] Recurring job is configured in `config/recurring.yml` for both dev and prod environments.

## Notes

- **Action-name collision**: the story called both the member transition and the list view `notes#archive` (likewise for `trash`). Renamed the listings to `notes#archived` / `notes#trashed` to avoid a controller action with two HTTP-method-dependent behaviours.
- **One list template, not two**: `archive.html.erb` and `trash.html.erb` were nearly identical; consolidated into `notes/list.html.erb` driven by a `@view` flag. Empty-state copy and the Empty-trash button toggle on that flag.
- **`destroy` is now soft-delete**: the regular UI's "Delete" sets `deleted_at`; `destroy_permanently` is the hard-delete path used only from `/trash`. The story-03 empty-on-blur path remains a hard delete via `Note#destroy` because there's never an editor-empty row worth preserving.
- **Task toggle Stimulus path**: `task_list_controller.js` uses `fetch` directly (rather than a button_to per checkbox) and pipes the response through `Turbo.renderStreamMessage`. The form-per-task approach would duplicate the GFM checkbox in markup; this keeps the rendered markdown clean. Optimistic rollback on network failure.
- Tests for the click-the-actual-checkbox UI path require a real browser. The Stimulus controller is wired correctly, the server endpoint has full controller + service test coverage, and `state_transitions_test#toggling a task via the TasksController…` hits the endpoint via rack_test.
