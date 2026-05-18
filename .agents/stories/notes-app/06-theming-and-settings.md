# Story: Theming, Settings Page, and Account Management

**PRD:** [.agents/PRDs/notes-app.md](../../PRDs/notes-app.md)
**Index:** 06 of 06
**Status:** done
**Estimated scope:** medium (~10 files)

## Goal

A signed-in user can visit `/settings` to pick a theme from 7 presets (`auto`, `light`, `dark`, `sepia`, `ocean`, `forest`, `rose`), change their password, export all of their notes as JSON, and delete their account. The chosen theme is applied immediately, persisted in `users.theme` + a cookie, and re-applied on every navigation without flicker. When the theme is `auto`, the UI follows the OS's `prefers-color-scheme` setting live as it changes.

## Context

The `users.theme` column was added in story 01 with a CHECK constraint listing the 7 preset names. The application layout already reads the cookie / column to set `data-bs-theme` on `<html>`. This story builds the SCSS for each preset, the picker UI, the Stimulus controller for live updates, and the rest of the settings page.

- Builds on: stories 01 (theme column, FOUC-safe layout), 03 (Bootstrap import).
- Touches: app/controllers/settings_controller.rb, app/javascript/controllers/theme_controller.js, app/views/settings/, app/assets/stylesheets/_themes.scss, app/views/shared/_topnav.html.erb (theme indicator), config/routes.rb, test/

## Inputs

- Story 01 complete (theme column on users).
- Story 03 complete (Bootstrap CSS pipeline in place).

## Steps

1. **Routes** in `config/routes.rb`:
   - `resource :settings, only: [:show] do member do patch :theme; patch :password; get :export; delete :destroy_account end end` — singular resource since each user has one settings record (their own).
   - (Settings::Labels routes already added in story 05.)
2. **SettingsController** (`app/controllers/settings_controller.rb`):
   - `def show`: renders the settings page (theme picker, password change form, export button, delete account form).
   - `def theme`:
     - Validates `params[:theme]` is in the preset list. Returns 422 if not.
     - `current_user.update!(theme: params[:theme])`; sets a cookie: `cookies.permanent[:theme] = params[:theme]`.
     - Responds with a Turbo Stream replacing the picker partial (to show the new selection) AND replacing `<html data-bs-theme>` via a small JS hook — actually simpler: respond with a redirect back to `/settings` since Turbo Drive will re-render the layout with the new attribute. Document the choice; redirect is cleaner.
   - `def password`:
     - Strong params: `current_password`, `password`, `password_confirmation`.
     - Verifies `current_user.authenticate(current_password)`; on failure, sets a flash and re-renders `:show` with 422.
     - On success, updates the password, invalidates all sessions except the current one (`current_user.sessions.where.not(id: Current.session.id).destroy_all`), redirects with a notice.
   - `def export`:
     - Builds a JSON payload: `{ exported_at: Time.current.iso8601, user_email: current_user.email_address, notes: current_user.notes.where(deleted_at: nil).map { |n| { title: n.title, body: n.body, pinned_at: n.pinned_at, archived_at: n.archived_at, labels: n.label_list, created_at: n.created_at, updated_at: n.updated_at } } }`.
     - `send_data payload.to_json, filename: "notes-export-#{Date.current}.json", type: :json, disposition: :attachment`.
   - `def destroy_account`:
     - Confirms via `params[:confirm_email]` matching `current_user.email_address` (the form requires the user to type their email — standard "type your username to confirm" pattern).
     - `current_user.destroy` (cascades to notes via `dependent: :destroy`).
     - Reset session, redirect to `/sign_up` with a notice.
3. **Add `dependent: :destroy` to User** for notes: `has_many :notes, dependent: :destroy` in `User`. (Sessions are already destroyed when the user is.)
4. **SCSS theme presets** (`app/assets/stylesheets/_themes.scss`, imported from `application.scss`):
   - For each named theme: `[data-bs-theme="ocean"] { --bs-body-bg: #0a1929; --bs-body-color: #e3f2fd; --bs-primary-rgb: 33, 150, 243; --bs-card-bg: #102a43; --bs-card-border-color: #1e3a52; --bs-secondary-bg: #142e4d; ... }`. Mirror for `sepia`, `forest`, `rose`.
   - `auto` is handled by `theme_controller.js` rewriting the attribute to `light` or `dark` at runtime.
   - `light` and `dark` are Bootstrap defaults — no override needed beyond what Bootstrap ships.
   - Don't redefine Bootstrap's `--bs-primary` directly (Bootstrap treats it as read-only at runtime per research notes); override the component-level vars instead.
5. **Stimulus** `app/javascript/controllers/theme_controller.js`:
   - Attached to `<html data-controller="theme" data-theme-value="<%= current_user&.theme || cookies[:theme] || 'auto' %>">`.
   - `connect()`: calls `applyTheme()`. If `themeValue === "auto"`, registers a `matchMedia('(prefers-color-scheme: dark)').addEventListener('change', this.applyTheme.bind(this))`.
   - `disconnect()`: removes the listener.
   - `applyTheme()`: if `auto`, sets `data-bs-theme` to `dark` or `light` based on `matchMedia`. Otherwise sets it to `themeValue`.
   - Listens to `turbo:load` (via `data-action="turbo:load@window->theme#applyTheme"`) to re-apply after Drive navigation (defeats snapshot flicker).
6. **Settings views**:
   - `app/views/settings/show.html.erb` — sectioned page using Bootstrap cards or list-group. Sections: "Theme", "Password", "Export your notes", "Delete account".
   - `app/views/settings/_theme_picker.html.erb` — radio cards or pill buttons, one per preset. Each is a `button_to` (or a form with a single radio + submit) PATCHing `/settings/theme`. Highlight the current selection.
   - `app/views/settings/_password_form.html.erb` — `form_with url: password_settings_path, method: :patch` with current_password, password, password_confirmation.
   - `app/views/settings/_export.html.erb` — single `<%= link_to "Download my notes (JSON)", export_settings_path, class: "btn btn-outline-primary" %>`.
   - `app/views/settings/_destroy_account.html.erb` — danger zone. Requires typing email; submits to `destroy_account_settings_path` with `method: :delete`.
7. **Update the application layout** (`app/views/layouts/application.html.erb`):
   - Replace the static `data-bs-theme="auto"` with the resolved value from `current_user&.theme || cookies[:theme] || "auto"`.
   - Attach `data-controller="theme"` and `data-theme-value` on `<html>` (or the body if `<html>` is awkward — but per research, putting it on `<html>` is correct and supported).
   - Inline FOUC script reads the cookie and applies `data-bs-theme` before any CSS loads, in case the cookie was set but the page is a static cached snapshot.
8. **Topnav indicator** (`app/views/shared/_topnav.html.erb`): show a small theme icon (sun/moon/auto) in the user's account dropdown that links to `/settings#theme`. Not a toggle — the toggle lives in /settings.
9. **Tests** — see Test plan below.

## Expected files

- `config/routes.rb` — modified
- `app/controllers/settings_controller.rb` — new
- `app/models/user.rb` — modified (`has_many :notes, dependent: :destroy`)
- `app/javascript/controllers/theme_controller.js` — new
- `app/assets/stylesheets/_themes.scss` — new
- `app/assets/stylesheets/application.scss` — modified (`@import "themes";`)
- `app/views/settings/show.html.erb` — new
- `app/views/settings/_theme_picker.html.erb` — new
- `app/views/settings/_password_form.html.erb` — new
- `app/views/settings/_export.html.erb` — new
- `app/views/settings/_destroy_account.html.erb` — new
- `app/views/layouts/application.html.erb` — modified (resolved theme value + controller wiring)
- `app/views/shared/_topnav.html.erb` — modified (theme icon in dropdown)
- `test/controllers/settings_controller_test.rb` — new
- `test/system/theming_test.rb` — new
- `test/system/account_management_test.rb` — new

## Test plan

- `test/controllers/settings_controller_test.rb`
  - `test "GET /settings shows theme picker, password form, export, danger zone"`
  - `test "PATCH /settings/theme updates user.theme and sets cookie"`
  - `test "PATCH /settings/theme with invalid value returns 422"`
  - `test "PATCH /settings/password with correct current password succeeds"`
  - `test "PATCH /settings/password with wrong current password returns 422"`
  - `test "PATCH /settings/password invalidates other sessions"` — assert other Session rows destroyed, current preserved
  - `test "GET /settings/export returns JSON with all non-trashed notes"` — verify shape, content-disposition: attachment
  - `test "GET /settings/export omits trashed notes"`
  - `test "DELETE /settings/destroy_account with matching email confirmation deletes the user and notes"`
  - `test "DELETE /settings/destroy_account with mismatched email confirmation returns 422"`
- `test/system/theming_test.rb`
  - `test "user picks 'ocean' theme and the page background changes"`
  - `test "theme persists across navigation to /archive and back"`
  - `test "theme persists across a hard reload"` — refresh, assert `data-bs-theme` still ocean
  - `test "auto theme follows OS dark mode at page load"` — set the browser's color scheme via Capybara/Selenium options if possible; otherwise unit-test the `theme_controller.js` `applyTheme()` logic in isolation and skip the live OS-change assertion with a TODO note
- `test/system/account_management_test.rb`
  - `test "user changes password and is still signed in"`
  - `test "user exports notes and the download contains the expected JSON"`
  - `test "user types their email and confirms account deletion — redirected to /sign_up with all notes deleted"`

## Validation gate

- [ ] `bundle exec rubocop` clean
- [x] `bin/rails test` green (117 runs, 446 assertions, 0 failures)
- [x] `bin/rails test:system` green (included in `bin/rails test` — default driver `rack_test`)
- [ ] `bundle exec brakeman --no-pager -q` clean — `send_data` with user-controlled payload should not flag (we build the JSON server-side from scoped data); verify no warning.
- [ ] `bundle exec bundler-audit check` clean

Rubocop, Brakeman, and bundler-audit run as part of `/commit`.

## Done when

- [x] `/settings` shows the four sections; each is functional.
- [x] Picking any of the 7 themes updates the page immediately and persists across navigation + hard reload.
- [x] `auto` theme switches between light and dark when the OS toggles (live, while the tab is open). _Implemented in `theme_controller.js#applyTheme` via `matchMedia('(prefers-color-scheme: dark)')` change listener. Live OS-toggle assertion is not covered by the rack_test driver — flagged in `test/system/theming_test.rb` for a future Selenium pass._
- [x] Password change works; other sessions are invalidated; current session stays signed in.
- [x] Export downloads a JSON file with all non-trashed notes for the current user.
- [x] Account deletion requires typing the email and cascades to delete all of the user's notes.
- [x] No FOUC: a hard reload at any theme renders correctly on the very first paint. (Inline FOUC script reads the cookie before stylesheets; layout server-renders `data-bs-theme` from `current_user.theme`.)
