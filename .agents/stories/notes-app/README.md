# Plan: Markdown Notes App

PRD: [.agents/PRDs/notes-app.md](../../PRDs/notes-app.md)

Six stories, ordered so the test suite stays green after every commit. Run them in order via `/implement .agents/stories/notes-app/NN-*.md` followed by `/commit`.

| # | Story | What it delivers |
|---|---|---|
| 01 | [Foundation — Auth, Dependencies, and Base Layout](01-foundation-auth-and-layout.md) | Rails 8 auth generator + registrations controller, `users.theme` column, gems (commonmarker, pg_search, acts-as-taggable-on, letter_opener_web), schema_format flip, Bootstrap-styled topnav + sidebar shell, signed-in user lands on an empty `/`. |
| 02 | [Note Model — Migration, Scopes, Search, and Labels](02-note-model.md) | `notes` table with timestamp-based state, generated `search_vector` tsvector + GIN index, `acts-as-taggable-on` install, `Note` model with scopes (`active`/`archived`/`trashed`/`pinned`/`unpinned`/`pinned_first`), `pg_search_scope`, and full model tests. |
| 03 | [Notes CRUD — Markdown Rendering and Inline Auto-Save Editor](03-notes-crud-render-and-inline-editor.md) | `NotesController` index/create/update/destroy, sanitized markdown rendering via `MarkdownRenderer` + custom scrubber (security-critical), inline expand-on-card editor with debounced auto-save, markdown toolbar, empty-on-blur discard, responsive CSS multi-column grid. |
| 04 | [State Transitions, Archive/Trash Views, and Interactive Task-List Checkboxes](04-state-transitions-and-task-toggle.md) | Pin/unpin/archive/unarchive/soft-delete/restore/destroy-permanently actions, `/archive` and `/trash` views, "Empty trash" with confirm, clickable task-list checkboxes in display mode that mutate the markdown source (`Notes::ToggleTask` service), nightly `TrashSweepJob`. |
| 05 | [Labels and Full-Text Search](05-labels-and-search.md) | Label input with typeahead from the editor, sidebar label list, `/labels/:name` view, `/settings/labels` for rename + delete-with-confirm, `/search?q=&scope=` results page (title + body + label names). |
| 06 | [Theming, Settings Page, and Account Management](06-theming-and-settings.md) | 7 preset themes (auto/light/dark/sepia/ocean/forest/rose) via `data-bs-theme` SCSS blocks, `theme_controller.js` with live `prefers-color-scheme` listener, `/settings` page (theme picker, password change with session invalidation, JSON export, account delete with email confirmation). |

## Story interdependencies

```
01 (foundation)
 └─ 02 (note model)
     └─ 03 (CRUD + inline editor)
         └─ 04 (state transitions + task toggle)
             └─ 05 (labels + search)
                 └─ 06 (theming + settings)
```

Each story is commit-shaped: ends with a green test suite (`rubocop` + `bin/rails test` + `bin/rails test:system` + `brakeman` + `bundler-audit`), is one logical change, and leaves the app in a navigable state at every step.

## Validation expectations

All stories use the full validation gate per `CLAUDE.md`:

- `bundle exec rubocop` — clean
- `bin/rails test` — green
- `bin/rails test:system` — green (every story from 01 onward includes system tests)
- `bundle exec brakeman --no-pager -q` — clean
- `bundle exec bundler-audit check` — clean

## Notable security-critical surfaces

- **Story 03 / `MarkdownScrubber`** — user-authored markdown is the only untrusted-input surface in the app. The scrubber's allowlist (input type=checkbox only; no id/class; no on*; no javascript: or data: URLs) is the single line of defense. The story includes an explicit test for every category.
- **Story 06 / account deletion + password change** — both require explicit confirmation (email typeback for deletion; current password for password change). Password change invalidates other sessions.
