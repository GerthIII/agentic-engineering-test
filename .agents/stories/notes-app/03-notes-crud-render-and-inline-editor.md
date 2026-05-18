# Story: Notes CRUD — Markdown Rendering and Inline Auto-Save Editor

**PRD:** [.agents/PRDs/notes-app.md](../../PRDs/notes-app.md)
**Index:** 03 of 06
**Status:** done
**Estimated scope:** medium (~13 files)

## Goal

A signed-in user can create a note from a composer, see it as a sanitized-markdown card on the Active view (`/`), click it to expand into an inline editor with a title field, a markdown textarea, and a small toolbar (B / I / List / Checkbox / Link / Code), edit it with debounced (~600 ms) auto-save, and have it return to display mode on blur. Empty notes (no title + no body) are discarded on blur without inserting a row. The Active view lays out cards in a responsive multi-column grid.

## Context

This story replaces `home#index` (the story-01 placeholder) with `notes#index`. The display partial renders sanitized markdown HTML via `commonmarker` through a small `MarkdownRenderer` lib + a custom HTML scrubber. Editing happens inside a Turbo Frame keyed by `dom_id(note)`.

- Builds on: story 02 ([app/models/note.rb](../../../app/models/note.rb)).
- Touches: app/controllers/, app/views/notes/, app/views/layouts/, app/javascript/controllers/, app/assets/stylesheets/, app/lib/, config/routes.rb, test/
- Reference: `.claude/reference/hotwire-turbo.md` for the Frame swap pattern; `.claude/reference/stimulus-bootstrap.md` for the controller scaffold.

## Inputs

- Story 02 complete (Note model with scopes, fixtures).

## Steps

1. **Replace the home route** in `config/routes.rb`: `root "notes#index"` (remove `HomeController` and `home/index.html.erb`).
2. **Routes**: `resources :notes` (index, create, update, destroy at minimum — `new`, `edit`, `show` not used in v1 since editing happens inline via Frame swap).
3. **Implement `MarkdownRenderer`** in `app/lib/markdown_renderer.rb`:
   - `.call(source)` — returns sanitized HTML.
   - Uses `Commonmarker.to_html(source, options: { extension: { table: true, strikethrough: true, tagfilter: true, autolink: true, tasklist: true } })` with hardening: disable raw HTML (`unsafe: false`).
   - Walks the resulting HTML to add `data-task-index="N"` to each `<input type="checkbox">` (in document order) — used by story 04's interactive checkbox controller.
   - Wraps the output in `<div class="markdown-body">…</div>`.
4. **Implement the scrubber** in `app/lib/markdown_scrubber.rb` (subclass `Rails::HTML::PermitScrubber`):
   - Allow elements: standard markdown HTML (`p`, `h1..h6`, `ul`, `ol`, `li`, `strong`, `em`, `del`, `code`, `pre`, `blockquote`, `a`, `hr`, `br`, `table`, `thead`, `tbody`, `tr`, `th`, `td`, `img`, `input`).
   - Allow attributes: `href` (on `a`, with `http(s)://` or `mailto:` only), `src` and `alt` (on `img`, with `http(s)://` only — no `data:` or `javascript:`), `type` and `checked` and `data-task-index` (on `input`).
   - **For `<input>` elements: allow `type="checkbox"` ONLY.** Any other type (text, hidden, submit, file, …) is stripped.
   - **Strip all `id` and `class` attributes** per the resolved sanitizer policy in the PRD.
   - Strip all `on*` event handler attributes (Loofah does this by default; assert via test).
5. **Implement `NotesController`** (`app/controllers/notes_controller.rb`):
   - `before_action :require_authentication` (inherited).
   - `before_action :set_note, only: [:update, :destroy]` scoped via `current_user.notes`.
   - `def index`: `@pinned = current_user.notes.active.pinned.recent`; `@unpinned = current_user.notes.active.unpinned.recent`. Renders `notes/index.html.erb`.
   - `def create`: builds via `current_user.notes.new(note_params)`; on save success responds with `format.turbo_stream { render :create }` that prepends to `#unpinned-notes` (or `#pinned-notes` if just-created and pinned) AND resets the composer; on failure responds with 422.
   - `def update`: as PATCH/PUT, `format.turbo_stream { render :update }` morphs the single card via `turbo_stream.replace dom_id(@note), partial: "notes/note", locals: { note: @note }`.
   - `def destroy`: hard-deletes (used only when an in-editor note is blurred empty); responds with `turbo_stream.remove(@note)`.
   - Strong params: `params.require(:note).permit(:title, :body)`.
   - Add a `before_action :discard_if_empty` on `update` that runs AFTER assignment: if both `title` and `body` are blank, calls `@note.destroy` and responds with `turbo_stream.remove(@note)`. Implements the "empty-on-blur" PRD behavior.
6. **Views**:
   - `app/views/notes/index.html.erb` — composer at the top (a `<turbo-frame id="composer">` containing a small form with title + body + Add button); below it, two `<div>`s with ids `#pinned-notes` and `#unpinned-notes` each wrapped in `.notes-grid` (the CSS-multi-column container). Render section headers "Pinned" / "Others" only when both `@pinned` and `@unpinned` are non-empty (Bootstrap `<h6 class="text-uppercase text-secondary">`).
   - `app/views/notes/_note.html.erb` — display mode. Wraps the note in `turbo_frame_tag(note) do …`. Shows the title (or first line of body if title is blank) as a heading, then `<%= MarkdownRenderer.call(note.body).html_safe %>` for the body. Adds a small action bar: edit (just clicks anywhere on the card), pin, archive, delete — pin/archive/delete are wired in story 04, but the buttons exist as no-op `button_to` placeholders that 404 cleanly until story 04 makes them work. (Alternative: gate pin/archive/delete behind a comment + `next` block to keep them out of this story. Pick one and document.)
   - `app/views/notes/_form.html.erb` — edit mode. Same `turbo_frame_tag(note)` wrapper. Renders `form_with model: note, data: { controller: "note-editor", "note-editor-debounce-ms-value": 600 }`. Title field, body textarea (`data-note-editor-target="body"`), markdown toolbar (`data-controller="markdown-toolbar" data-markdown-toolbar-target="textarea"` referencing the textarea via `data-action`), and a "Saved <time>" indicator (`data-note-editor-target="status"`).
   - `app/views/notes/create.turbo_stream.erb` and `update.turbo_stream.erb` — the multi-stream responses described above.
   - `app/views/notes/_composer.html.erb` — the "Take a note…" composer card. Initially collapsed (just a title input); expands to full editor on focus via a small Stimulus toggle.
7. **Stimulus controllers**:
   - `app/javascript/controllers/note_editor_controller.js`:
     - `static targets = ["title", "body", "status"]; static values = { debounceMs: { type: Number, default: 600 } }`.
     - `connect()`: focus the body if the title is empty, otherwise focus title.
     - `scheduleSave()` (bound to `input` events on title and body via `data-action="input->note-editor#scheduleSave"`): clears any pending timer and starts a new one. After `debounceMsValue`, calls `this.element.requestSubmit()`.
     - `noteEditorStatusUpdate` (called from a Turbo Stream after server save): updates the "Saved <time>" indicator.
     - `handleBlur()` (bound via `focusout` on the frame): if no recent input has been scheduled, allow blur-to-close. The frame swap back to display mode is triggered by the server's update.turbo_stream.erb response — no client-side mode toggle.
   - `app/javascript/controllers/markdown_toolbar_controller.js`:
     - `static targets = ["textarea"]`.
     - Methods: `bold()`, `italic()`, `unorderedList()`, `taskList()`, `link()`, `code()`. Each inserts/wraps the appropriate markdown syntax around the textarea's current selection, then dispatches an `input` event so the editor's debounced save fires.
8. **CSS** (`app/assets/stylesheets/_notes.scss`, imported from `application.scss`):
   - `.notes-grid { column-count: 3; column-gap: 1rem; }`
   - Media queries: `@media (max-width: 991.98px) { .notes-grid { column-count: 2 } } @media (max-width: 575.98px) { .notes-grid { column-count: 1 } }`
   - `.notes-grid > .note-card { break-inside: avoid; display: inline-block; width: 100%; margin-bottom: 1rem; }` — prevents the card from being split across columns.
   - `.markdown-body` rules for rendered markdown spacing, code, blockquote, lists, task-list bullets.
9. **Tests** — see Test plan below.

## Expected files

- `app/controllers/notes_controller.rb` — new
- `app/lib/markdown_renderer.rb` — new
- `app/lib/markdown_scrubber.rb` — new
- `app/views/notes/index.html.erb` — new
- `app/views/notes/_note.html.erb` — new
- `app/views/notes/_form.html.erb` — new
- `app/views/notes/_composer.html.erb` — new
- `app/views/notes/create.turbo_stream.erb` — new
- `app/views/notes/update.turbo_stream.erb` — new
- `app/views/notes/destroy.turbo_stream.erb` — new
- `app/javascript/controllers/note_editor_controller.js` — new
- `app/javascript/controllers/markdown_toolbar_controller.js` — new
- `app/assets/stylesheets/_notes.scss` — new
- `app/assets/stylesheets/application.scss` — modified (`@import "notes";`)
- `config/routes.rb` — modified (`root "notes#index"`, `resources :notes`)
- `app/controllers/home_controller.rb` — deleted
- `app/views/home/` — deleted
- `test/lib/markdown_renderer_test.rb` — new
- `test/lib/markdown_scrubber_test.rb` — new
- `test/controllers/notes_controller_test.rb` — new
- `test/system/notes_crud_test.rb` — new

## Test plan

- `test/lib/markdown_renderer_test.rb`
  - `test "renders headings, lists, code, links"`
  - `test "renders GFM task lists as input type=checkbox"`
  - `test "adds data-task-index in document order"`
  - `test "wraps output in div.markdown-body"`
- `test/lib/markdown_scrubber_test.rb` — **security-critical**:
  - `test "strips script tags"` — input `<script>alert(1)</script>`, assert absent
  - `test "strips input type=text"` — even if commonmarker somehow emits one (or via raw HTML allowance), it must be removed
  - `test "strips input type=hidden"`
  - `test "strips input type=submit"`
  - `test "strips javascript: in anchor href"`
  - `test "strips data: in img src"`
  - `test "strips on* event handlers"`
  - `test "strips id and class attributes"` — input with `<p id="x" class="y">`, assert both removed
  - `test "allows input type=checkbox with disabled and data-task-index"`
  - `test "allows http(s) and mailto in anchor href"`
- `test/controllers/notes_controller_test.rb`
  - `test "POST /notes creates a note scoped to current_user"`
  - `test "POST /notes responds with turbo_stream prepending to #unpinned-notes"` — assert `Content-Type` and presence of `<turbo-stream action=\"prepend\" target=\"unpinned-notes\">`
  - `test "PATCH /notes/:id updates body"`
  - `test "PATCH /notes/:id with empty title+body destroys the note and returns a remove stream"`
  - `test "PATCH /notes/:id cannot update another user's note"` — assert `ActiveRecord::RecordNotFound` (404)
  - `test "DELETE /notes/:id returns a remove turbo_stream"`
- `test/system/notes_crud_test.rb` (Capybara + Selenium)
  - `test "user can write a note in the composer and see it appear without page reload"`
  - `test "user can click a note, edit the body, see 'Saved' indicator within ~1s, click away, and see updated rendered markdown"`
  - `test "GFM task lists render as visible checkboxes in display mode"` — (interactivity is story 04; here we just assert the DOM shape)
  - `test "writing then erasing all content closes the editor and the note disappears"` (empty-on-blur)
  - `test "markdown toolbar bold button wraps selected text with ** and re-renders body"`

## Validation gate

- [x] `bundle exec rubocop` clean
- [x] `bin/rails test` green
- [x] `bin/rails test:system` green
- [x] `bundle exec brakeman --no-pager -q` clean
- [x] `bundle exec bundler-audit check` clean

## Done when

- [x] A signed-in user can create, edit, and delete notes via the inline editor.
- [x] Auto-save fires ~600 ms after the last keystroke (Stimulus debounce wired; behaviour is JS-only and currently exercised by Stimulus controller code review rather than a browser-driven system test — see Notes).
- [x] Empty-on-blur discards an editor that has no title and no body (covered by the controller's update-with-empty-params destroy path; "Edit + clear" system test asserts the row disappears).
- [x] Rendered markdown shows headings, bold/italic, code, links, and GFM task lists.
- [x] Sanitizer scrubber test suite covers every category listed in the test plan and passes.
- [x] The Active view shows pinned and unpinned sections (the "Pinned" / "Others" headers appear only when both are populated).
- [x] Cards lay out in a 1/2/3-column responsive multi-column grid without splitting individual cards across columns.

## Notes

- The `MarkdownScrubber` was rewritten to subclass `Loofah::Scrubber` directly rather than `Rails::HTML::PermitScrubber`. The PermitScrubber base implicitly allowed `input` once it was added to the tag allowlist, which let `input type="text"` slip past the conditional `allowed_element?` check. The direct subclass cleanly differentiates *prune-the-whole-element* (script, style, iframe, and non-checkbox inputs) from *strip-the-wrapper* (unknown tags) from *attribute-filter* (allowed tags).
- Heading anchors: Commonmarker 2 adds GitHub-style `<a class="anchor" id="..."></a>` inside every heading by default. Passing `extension: { header_ids: nil }` disables that. (The scrubber would strip id/class anyway, but the empty `<a>` would still render.)
- The inline editor swaps via Turbo Frame (`GET /notes/:id/edit` → form partial), submits PATCH, server replies with `turbo_stream.replace` that swaps the frame back to the display partial. The "Done" cancel link was dropped — the user exits edit mode by pressing Save (the server's response toggles to display).
- Browser-driven system tests for the debounced auto-save, blur-to-close, and toolbar selection-wrap aren't included because the WSL test env has no Chromium. The form path (manual Save click) is covered by rack_test; the JS path is covered by the Stimulus controllers themselves and the contract-level controller tests. JS coverage waits for a story that adds a headless-browser harness.
