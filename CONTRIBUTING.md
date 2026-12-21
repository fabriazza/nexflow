# Contributing to Nexflow

Thanks for considering a contribution. Issues, bug reports, documentation fixes and pull requests are all welcome.

## Development setup

1. Install Ruby (see `.ruby-version`), Node.js (see `.node-version`) and PostgreSQL.
2. `bundle install && yarn install`
3. `bin/rails db:create db:migrate db:seed`
4. `bin/dev` (or `overmind s`) and open <http://localhost:3000>
5. `bundle exec rspec`, `bin/rubocop`, `bin/brakeman`

## Pull requests

- Keep changes focused; one feature or fix per pull request.
- Add or update specs for behavior changes.
- Run `bundle exec rspec`, `bin/rubocop` and `bin/brakeman` before opening the PR.
- Update `CHANGELOG.md` under `Unreleased` for user-visible changes.
- Update README/docs when adding a new ingestion source, config option or UI screen.

## Style

- Ruby: RuboCop Rails Omakase (`.rubocop.yml`).
- Views: ERB + Tailwind utility classes using the tokens in `app/assets/stylesheets/application.tailwind.css`; avoid ad-hoc colors outside the theme.
- Translations: every user-facing string goes through `config/locales/en.yml` and `config/locales/it.yml`.
- Commits: short imperative subject, e.g. `feat(ingest): add CSV importer preview`.

## Reporting security issues

Do not open public issues for vulnerabilities; see `SECURITY.md`.
