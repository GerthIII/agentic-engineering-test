# Story: Foundation — Auth, Dependencies, and Base Layout

**PRD:** [.agents/PRDs/notes-app.md](../../PRDs/notes-app.md)
**Index:** 01 of 06
**Status:** done
**Estimated scope:** medium (auth generator emits ~8 files; story authors ~6 more)

## Goal

A new visitor can sign up, sign in, request a password reset, and sign out. Once signed in they land on an empty `/` page with the app's chrome (top nav with brand + sign-out, left sidebar shell with view links) wrapped in a Bootstrap-styled layout. No notes feature yet — just the shell.

## Context

The repo is a bare Rails 8.1 template: no auth, no models beyond `ApplicationRecord`, no routes beyond `/up` health, `application.html.erb` is the default. We're laying the spine.

- Builds on: [config/routes.rb:1-14](../../../config/routes.rb#L1-L14) (currently empty), [app/controllers/application_controller.rb](../../../app/controllers/application_controller.rb), [Gemfile:1-67](../../../Gemfile)
- Touches: Gemfile, package.json, config/application.rb, app/controllers/, app/models/, app/views/layouts/, app/views/shared/, app/views/sessions/, app/views/passwords/, app/views/registrations/, app/javascript/, app/assets/stylesheets/, db/migrate/, test/
- Reference: see `.claude/reference/rails-architecture.md` for the layout convention. Layout sets `data-bs-theme` on `<html>` from a cookie (with `auto` as the default) so the theme renders correctly before any JS — see `theme_controller.js` later in story 06.

## Inputs

None. This is the foundation story.

## Steps

1. **Add gems** to `Gemfile`: `commonmarker` (markdown), `pg_search` (FTS), `acts-as-taggable-on` (labels). Dev-only: `letter_opener_web` mounted at `/letter_opener`. Uncomment `gem "bcrypt", "~> 3.1.7"` — required by `has_secure_password`. Run `bundle install`.
2. **Add JS dep** via yarn: `stimulus-use` (for debounced action support in later stories). Update `package.json` and run `yarn install`.
3. **Flip schema format** to SQL in `config/application.rb`: `config.active_record.schema_format = :sql`. We will need this in story 02 for the persisted tsvector + GIN index.
4. **Generate auth** via `bin/rails generate authentication`. Inspect the generated migration, `User`, `Session`, `Current`, `SessionsController`, `PasswordsController`, and views. Generator emits `db/migrate/...create_users.rb` and `..._create_sessions.rb`.
5. **Add `theme` column to users** with a separate migration: `bin/rails generate migration AddThemeToUsers theme:string`. Hand-edit to set `default: "auto", null: false`. Allowed values enforced via a CHECK constraint listing the 7 preset slugs (`auto`, `light`, `dark`, `sepia`, `ocean`, `forest`, `rose`). This is the only User column we add; the picker UI is in story 06.
6. **Write `RegistrationsController`** (hand-rolled, ~30 lines): `new` renders `users/new`-style form, `create` builds a `User`, calls `save`, on success sets the session cookie via `Current.session = user.sessions.create!`, and redirects to `/`. On failure, renders `:new` with `status: :unprocessable_entity`. Strong params: `email_address`, `password`, `password_confirmation`.
7. **Add registrations view**: `app/views/registrations/new.html.erb` with `form_with model: @user, url: registrations_path` — title field, email, password, confirmation. Bootstrap form classes per `.claude/reference/stimulus-bootstrap.md`. Style the generated `sessions/new` and `passwords/new`/`edit` similarly.
8. **Wire routes** in `config/routes.rb`:
   - Auth generator already adds `resource :session` and `resources :passwords, param: :token`. Keep those.
   - Add `resource :registration, only: [:new, :create]` (singular — no index of registrations).
   - Add `get "/sign_up" => "registrations#new"`, `get "/sign_in" => "sessions#new"` named aliases for clarity.
   - Mount `letter_opener_web` at `/letter_opener` (dev only).
   - Set `root "home#index"` (placeholder controller; story 03 replaces it with `notes#index`).
9. **Create placeholder `HomeController#index`** that requires authentication and renders an empty state ("No notes yet."). This is replaced wholesale in story 03.
10. **Build the application layout** (`app/views/layouts/application.html.erb`):
    - `<html data-bs-theme="<%= cookies[:theme] || 'auto' %>">` — server-rendered to defeat FOUC.
    - One inline `<script>` BEFORE the stylesheet `<link>` that reads the theme cookie and applies `data-bs-theme` if missing. This is the FOUC-prevention guard for the case where the cookie was set by JS after the page was cached.
    - `<%= stylesheet_link_tag "application", "data-turbo-track": "reload" %>` and `<%= javascript_include_tag "application", "data-turbo-track": "reload", type: "module" %>`.
    - Render `shared/_topnav.html.erb` (brand "Quill" or chosen name, account dropdown with sign-out, search field placeholder — non-functional in this story).
    - Render `shared/_sidebar.html.erb` (links to `/`, `/archive`, `/trash`; placeholder Labels heading). Mobile: collapsible via Bootstrap offcanvas.
    - Render flash messages.
    - `<%= yield %>`.
11. **Set up Bootstrap import** in `app/assets/stylesheets/application.bootstrap.scss` (`@import "bootstrap/scss/bootstrap"`) and `app/javascript/application.js` (`import "bootstrap"`). Make sure `cssbundling-rails` builds the SCSS via the existing `package.json` scripts. Add minimal `app/assets/stylesheets/application.scss` that imports `application.bootstrap.scss` and a new `_layout.scss` partial with the sidebar/topnav structure.
12. **Auth helper** in `ApplicationController`: `before_action :require_authentication` (declared by generator) and a `current_user` helper that delegates to `Current.user`. Skip authentication on session/registration/password controllers via `allow_unauthenticated_access`.

## Expected files

Generator-emitted (commit as-is, optionally tweaked):

- `db/migrate/{ts}_create_users.rb` — new
- `db/migrate/{ts}_create_sessions.rb` — new
- `app/models/user.rb` — new
- `app/models/session.rb` — new
- `app/models/current.rb` — new
- `app/controllers/sessions_controller.rb` — new
- `app/controllers/passwords_controller.rb` — new
- `app/mailers/passwords_mailer.rb` — new
- `app/views/passwords_mailer/reset.text.erb` — new (plain text only per PRD)
- `app/views/sessions/new.html.erb` — new (style for Bootstrap)
- `app/views/passwords/new.html.erb` — new
- `app/views/passwords/edit.html.erb` — new
- `app/controllers/application_controller.rb` — modified by generator

Hand-written:

- `Gemfile` — modified (add `commonmarker`, `pg_search`, `acts-as-taggable-on`, `letter_opener_web`; uncomment `bcrypt`)
- `Gemfile.lock` — modified
- `package.json` — modified (add `stimulus-use`)
- `config/application.rb` — modified (`schema_format = :sql`)
- `db/migrate/{ts}_add_theme_to_users.rb` — new (theme:string default "auto", CHECK constraint)
- `db/structure.sql` — new (replaces `db/schema.rb`)
- `app/controllers/registrations_controller.rb` — new
- `app/controllers/home_controller.rb` — new (placeholder; replaced in story 03)
- `app/views/registrations/new.html.erb` — new
- `app/views/home/index.html.erb` — new (empty state placeholder)
- `app/views/layouts/application.html.erb` — modified
- `app/views/shared/_topnav.html.erb` — new
- `app/views/shared/_sidebar.html.erb` — new
- `app/assets/stylesheets/application.bootstrap.scss` — new (imports Bootstrap)
- `app/assets/stylesheets/application.scss` — new (imports bootstrap + layout partial)
- `app/assets/stylesheets/_layout.scss` — new
- `app/javascript/application.js` — modified (import bootstrap)
- `config/routes.rb` — modified
- `test/controllers/registrations_controller_test.rb` — new
- `test/controllers/sessions_controller_test.rb` — new (generator may emit; verify)
- `test/system/authentication_flow_test.rb` — new

## Test plan

- `test/controllers/registrations_controller_test.rb`
  - `test "GET /sign_up renders the form"`
  - `test "POST /registration creates a user and signs them in"`
  - `test "POST /registration with mismatched confirmation re-renders with 422"`
  - `test "POST /registration with duplicate email re-renders with 422"`
- `test/controllers/sessions_controller_test.rb`
  - `test "POST /session signs in a user with correct password"`
  - `test "POST /session with wrong password renders 422"`
  - `test "DELETE /session signs out"`
- `test/system/authentication_flow_test.rb`
  - `test "user can sign up, see empty notes page, sign out, sign in again"` (Capybara + Selenium)
  - `test "unauthenticated visit to / redirects to /sign_in"`
- `test/models/user_test.rb`
  - `test "theme defaults to 'auto'"`
  - `test "theme rejects values outside the preset list"` (DB-level CHECK constraint — assert via `ActiveRecord::StatementInvalid`)

## Validation gate

- [x] `bundle exec rubocop` clean
- [x] `bin/rails test` green
- [x] `bin/rails test:system` green
- [x] `bundle exec brakeman --no-pager -q` clean
- [x] `bundle exec bundler-audit check` clean

## Done when

- [x] `bin/rails db:prepare` runs cleanly on a fresh DB; `db/structure.sql` is checked in instead of `db/schema.rb`.
- [x] Visiting `/` while unauthenticated redirects to `/sign_in`.
- [x] A new user can sign up at `/sign_up`, lands on `/` showing the empty state, sees the top nav with sign-out, sidebar with view links.
- [x] A signed-in user can sign out and sign back in.
- [x] Password reset emails open in `/letter_opener` in development.
- [x] `<html>` element carries `data-bs-theme="auto"` for a brand-new visitor.
- [x] All tests pass.

## Notes

- System tests use the `rack_test` driver (no browser); the local WSL environment does not have Chrome/Chromium. JS-dependent system tests in later stories can opt in via `driven_by :selenium, using: :headless_chrome` once a browser is installed.
- `application.bootstrap.scss` is now imported by `application.scss` (which is the build entry); `package.json`'s `build:css:compile` script was updated accordingly.
- Sessions controller tests were emitted by the generator and kept as-is. The story's "POST /session with wrong password renders 422" was not adopted because the generator's default is a redirect with `alert:` — keeping convention beats fighting the generator.
