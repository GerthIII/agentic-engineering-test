# PRD: Markdown Notes App

**Slug:** notes-app
**Created:** 2026-05-13
**Status:** draft

## Problem

Google Keep's card-wall UX is a great fit for capturing fast, mixed-purpose notes, but it imposes a rigid format split: a note is either a checklist or prose, never both. Users who want to write "the recipe **and** the shopping checklist" in a single card are forced to split notes or abandon Keep for a heavier markdown tool. This app keeps Keep's spatial feel while letting markdown — headings, prose, code, links, and GFM task lists — mix freely within one note. It is also a self-hosted alternative for users who do not want their personal notes living in a third-party cloud.

## Users

- **Signed-in note-takers** (the only user type). Each account is a single individual managing their own private notes. No sharing, no admin role, no public surface.
- Implicit: the developer running the app locally during the PIV loop (registration must work end-to-end without external services).

## Success criteria

A user can:

- Sign up with email + password and be logged in immediately, without an email confirmation step.
- Reset their password via an emailed link.
- Create a note by clicking a composer and typing into a title + markdown body; if both fields are left empty, no note is saved on blur.
- See their notes laid out as a responsive multi-column card wall (1 column on phones, 2 on tablets, 3+ on desktop).
- Render markdown in display mode, including headings, bold/italic, code, links, and GFM task lists, mixed freely within one note.
- Click a rendered task-list checkbox in display mode and have it toggle + persist without entering edit mode, with no visible page reload.
- Click a card to expand it into an inline editor, edit the title and markdown body, and have changes auto-save approximately 600 ms after the last keystroke. The card returns to display mode on blur.
- Use a small editor toolbar to insert Bold, Italic, List, Checkbox, Link, and Code markdown around the current textarea selection.
- Pin and unpin notes; pinned notes appear in a "Pinned" section above unpinned notes on the Active view.
- Archive a note (moves it to `/archive`) and unarchive it (returns to Active).
- Soft-delete a note (moves it to `/trash`), restore it, or permanently delete it. Notes in trash older than 7 days are hard-deleted automatically.
- Attach unlimited labels to a note, with new labels auto-created on first use. Visit `/labels/:name` to see active notes with that label. Rename or delete labels at `/settings/labels`.
- Search across titles, bodies, and label names from a nav bar search field; the search scope respects the current view (Active / Archive / Trash).
- Pick a theme from a set of presets (`auto`, `light`, `dark`, plus `sepia`, `ocean`, `forest`, `rose`). The picked theme persists across navigations and full reloads without a flash of the previous theme. `auto` follows `prefers-color-scheme`.
- Export all of their notes as JSON, change their password, and delete their account from `/settings`.

## Scope

### In scope

- Email + password auth via Rails 8's built-in `bin/rails generate authentication` (sessions table, password reset, current user helpers).
- `Note` model with `title`, `body` (raw markdown), `pinned_at`, `archived_at`, `deleted_at`, and a persisted `search_vector` tsvector. Soft delete via explicit scopes — no default scope.
- Markdown rendering with `commonmarker`, sanitized with a custom `rails-html-sanitizer` scrubber that permits `<input type="checkbox">` only.
- Interactive GFM task-list checkboxes in display mode: click toggles the Nth `- [ ]` in the raw markdown via a server endpoint, Turbo Stream morphs the card.
- Inline expand-on-card editor with debounced (~600 ms) auto-save via Turbo Stream morph.
- Editor toolbar for B / I / list / checkbox / link / code (markdown-syntax inserter, not WYSIWYG).
- Empty-note discard on blur (no title and no body → no insert / hard-delete row).
- Pin, archive, soft-delete, restore, permanent delete, and "Empty trash" actions.
- Three primary views: Active (`/`), Archive (`/archive`), Trash (`/trash`). Active shows pinned and unpinned sections in one page; the "Pinned" / "Others" headers appear only when both sections are non-empty.
- Labels via `acts-as-taggable-on`. Sidebar lists labels. `/labels/:name` filters active notes. `/settings/labels` for rename/delete.
- Full-text search via `pg_search` with a persisted tsvector + GIN index, scoped to the current view.
- Bootstrap 5.3 `data-bs-theme` theming. Preset themes only. Default `auto`. Server-rendered from `users.theme` (cookie-mirrored) to prevent FOUC. Stimulus controller re-applies the attribute on `turbo:load`.
- Responsive layout via CSS multi-column (`column-count` + `break-inside: avoid`).
- Settings page (`/settings`): change password, pick theme, export notes as JSON, delete account.
- Solid Queue recurring job: nightly hard-delete of notes where `deleted_at < 7.days.ago`.

### Out of scope (explicitly)

- Sharing or collaboration between users — single-tenant per account by design.
- Reminders, notifications, push, or email digests — out of v1 feature surface.
- Image, audio, video, or arbitrary file attachments — keeps storage and sanitization simple.
- Real-time multi-device sync — sessions on multiple devices work, but no live push channel.
- Public API endpoints for third parties — internal UI uses Turbo Frames/Streams, not JSON APIs.
- Offline mode / PWA install prompt — out of v1.
- Native mobile apps — responsive web only.
- Per-note background color (Keep-style swatches) — deferred to v2.
- Drag-to-reorder of cards (no Muuri) — deferred to v2.
- OAuth (Google/Apple sign-in), 2FA, WebAuthn — deferred.
- Custom color pickers or per-token theme overrides — presets only.
- Rich text WYSIWYG — raw markdown textarea + toolbar buttons only.

## Technical notes

- **Models / migrations:**
  - `User` (generated by `bin/rails generate authentication`) plus added columns: `theme:string default:"auto" null:false`. Add `acts-as-taggable-on` `:tag` and `:tagging` tables via the gem's generator.
  - `Note`: `belongs_to :user`, columns `title:string`, `body:text`, `pinned_at:datetime`, `archived_at:datetime`, `deleted_at:datetime`, `search_vector:tsvector`. Indexes: `(user_id, pinned_at)`, `(user_id, archived_at)`, `(user_id, deleted_at)`, and a GIN index on `search_vector`. Soft-delete pattern uses explicit scopes — **do not** declare a `default_scope`.
  - `acts_as_taggable_on :labels` on `Note` (uses the "labels" tag context, separate from any future contexts).
  - `pg_search_scope :search` with `tsvector_column: :search_vector` on `Note`. The `search_vector` column is updated by an `ActiveRecord` callback (or a database trigger; choose at plan time) covering title + body + the labels' names.
  - Set `config.active_record.schema_format = :sql` to preserve the GIN index and tsvector column in `db/structure.sql`.

- **Routes / controllers:**
  - Auth routes from the generator: `/session`, `/passwords` (reset). Add a `/registrations#new`+`create` controller (~30 lines) since the generator does not scaffold signup.
  - `resources :notes` with member actions for `pin`, `unpin`, `archive`, `unarchive`, `restore`, and `destroy_permanently`. Plus a nested route: `patch /notes/:id/tasks/:index/toggle` for interactive checkboxes.
  - `get '/' => 'notes#index'` for Active view. `get '/archive' => 'notes#archive'`. `get '/trash' => 'notes#trash'`. `delete '/trash' => 'notes#empty_trash'`.
  - `get '/labels/:name' => 'notes#by_label'` (use `constraints` to permit URL-safe label names).
  - `get '/search' => 'notes#search'`.
  - `resource :settings, only: [:show]` plus members: `patch :password`, `patch :theme`, `get :export`, `delete :destroy_account`. `resources :labels, only: [:index, :update, :destroy]` under a `settings` namespace for label management at `/settings/labels`.

- **Views / Stimulus:**
  - Layout sets `data-bs-theme` on `<html>` from `current_user.theme` (or cookie for guests). Layout includes a one-time inline `<script>` that reads the cookie before stylesheet load to harden against FOUC.
  - Note card partial `app/views/notes/_note.html.erb` renders display-mode HTML (sanitized markdown) wrapped in a Turbo Frame keyed by `dom_id(note)`. Inline editor partial `_form.html.erb` swaps into the frame on click.
  - Stimulus controllers (`app/javascript/controllers/`):
    - `theme_controller.js` — re-applies `data-bs-theme` on `turbo:load` and reacts to `matchMedia('(prefers-color-scheme: dark)')` changes when theme is `auto`.
    - `note_editor_controller.js` — debounced auto-save (~600 ms), blur-to-close, empty-on-blur discard.
    - `markdown_toolbar_controller.js` — wraps/inserts markdown syntax around the current textarea selection.
    - `task_list_controller.js` — un-disables rendered checkboxes and submits a `PATCH /notes/:id/tasks/:index/toggle` on `change`.
    - `label_input_controller.js` — typeahead-style label add (auto-create on Enter).
  - Use Turbo 8 morph refreshes (`<%= turbo_refreshes_with method: :morph, scroll: :preserve %>` in `application.html.erb`) so that auto-save and checkbox toggles preserve scroll and cursor.

- **Background work:**
  - Solid Queue recurring job `TrashSweepJob` scheduled nightly: `Note.where("deleted_at < ?", 7.days.ago).delete_all`.

- **External services:**
  - Email send for password reset only. Use Action Mailer with `letter_opener_web` mounted at `/letter_opener` in development. Production SMTP config is deferred — left as a config gap to fill at deploy.

## Open questions

All resolved during `/plan_feature` on 2026-05-13:

- **Search results UX:** dedicated `/search?q=...&scope=active|archive|trash` page. Single combined list (not split by section). Each result card links back to its source view.
- **Label deletion:** confirmation modal showing the count of affected notes. Notes are kept; only the tagging rows are destroyed.
- **`auto` theme live updates:** yes — `theme_controller.js` registers a `prefers-color-scheme` change listener and re-applies `data-bs-theme` immediately when the OS toggles.
- **Sanitizer attribute policy:** strip both `id` and `class` from rendered markdown HTML entirely. Rendered content is styled via descendant selectors under `.markdown-body`.
- **Password reset email:** plain text only — keeps the mailer simple and avoids needing a themed HTML template in v1.

## Out of band

- **Data migration:** none — this is a greenfield feature in a fresh template. The `Note` table is new.
- **Schema format switch:** moving from `schema.rb` to `structure.sql` is a one-line change but affects every future migration's diff. Call this out in the first DB-touching commit.
- **Security review:** the markdown render path is the only untrusted-input surface. The sanitizer scrubber for `<input type="checkbox">` is security-critical — any allowance beyond `type="checkbox"` (especially `type="hidden"`, `type="submit"`, or arbitrary attributes) is a phishing vector. Add a dedicated Minitest unit test asserting that malicious inputs in markdown bodies (script tags, `<input type="text">`, `javascript:` URLs, `on*` handlers) are stripped. Run `bundle exec brakeman` as part of the validation gate per `CLAUDE.md`.
- **Observability:** none beyond Rails' default logs in v1.
- **Feature flag:** none — the entire app is the feature.
- **Performance budget:** target sub-200 ms server response for the Active view at 1,000 notes per user. The persisted tsvector + GIN index + `(user_id, pinned_at)` and `(user_id, archived_at)` indexes are the load-bearing pieces; verify with a seed-generated benchmark before declaring v1 done.
