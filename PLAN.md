# Nexflow — MIT Open Source Utility Monitoring Platform

## Context

Nexflow is a Rails 8.1 recruiting-test app: Devise auth, `Consumption` (user, `utility_type_id`, `value`, `reading_date`), global `UtilityType` seeded in Italian, one dashboard with filters + Ruby-side stats. No ingestion API, no meters abstraction, no forecasting, no real-time view. Pinned toolchain is stale: Ruby 3.4.2, Node 22.8.0, Devise 4.9, rspec-rails 6.1, Postgres 17 in docs.

Goal: turn it into a self-hosted, MIT-licensed utility consumption tracker: manual entry + IoT ingestion (REST, webhook, CSV/JSON, KNXnet/IP direct + KNX bridge, optional MQTT), analysis + cost + statistical forecast, Ferrite-style dark terminal UI, and a fullscreen read-only home-monitor view (browser + PWA). English + Italian.

Decisions confirmed by user:
- Keep name "Nexflow", MIT license. Single-user self-host typical (keep Devise accounts, no multi-tenant orgs).
- Deploy via Docker Compose (bundled Postgres) **and** Kamal.
- MQTT broker not present now → MQTT adapter optional/config-gated; REST + webhook + CSV/JSON + KNX direct and bridge all supported.
- One site, multiple meters per utility.
- Built-in statistical forecast only, horizons days (7/30) and months (3/6/12, needs enough history).
- Monitor: per-account read-only token URL, fullscreen browser/PWA, shows forecast + cost.
- Costs/tariffs in scope.
- i18n: English + Italian.

## Toolchain & dependency upgrades (M0, before any feature work)

Upgrade to current releases before feature work so migrations/tests target the final stack. Latest checked on rubygems / endoflife.date:

| Component | Current | Target |
|---|---|---|
| Ruby | 3.4.2 | **4.0.10** (`.ruby-version`, Dockerfile `ARG RUBY_VERSION`); fallback 3.4.13 only if a gem is incompatible |
| Rails | 8.1.1 | **8.1.4.1** (requires Ruby >= 3.2, works with 4.0) |
| Node | 22.8.0 | **24 LTS** (`.node-version`, Dockerfile `ARG NODE_VERSION`) |
| PostgreSQL | 17 | **18** (`docker-compose.yml`, docs; local dev can stay on installed PG) |
| Devise | 4.9 | **5.0.4** (major: verify controller/params changes, run auth specs) |
| turbo-rails / stimulus-rails | 8.0 / 3.2 | **2.0.23 / 1.3.4** (major Turbo 2: update pins/config, smoke test Turbo Drive/confirm) |
| rspec-rails | 6.1 | **8.1.0** (major: verify generator/support config, existing specs green) |
| pg / puma | 1.x / 6.x | **1.7.1 / 8.2.0** |
| propshaft / bootsnap / thruster | — | **1.3.2 / 1.27.0 / 0.1.29** |
| solid_queue / solid_cable / solid_cache | 1.x | **1.7.2 / 4.1.0 / 1.0.10** (run their install/migration generators) |
| jsbundling-rails / cssbundling-rails | — | **1.3.1 / 1.4.3** |
| kamal / brakeman / rubocop-rails-omakase | — | **2.13.0 / 8.1.1 / 1.1.0** |
| Tailwind CSS / esbuild | 4.1.18 / 0.27.2 | latest 4.x / latest 0.x via `yarn upgrade` (lockfile in repo) |
| New gems | — | `rails-i18n` **8.1.2**, `knx` **1.0.1**, `mqtt` **0.7.0** |

Method: `bundle outdated` → bump Gemfile/Gemfile.lock constraints → `bundle exec rails app:update` (review diffs, keep app conventions) → run existing specs/rubocop/brakeman + dev smoke test (`bin/dev`), fix breakage per major (Devise 5, Turbo 2, rspec-rails 8). JS deps: `yarn up '*'` and rebuild assets. `package.json` add `uplot` (chart lib) at latest version. Dockerfile/Kamal updated for Ruby 4.0 / Node 24 / PG 18. Commit upgrades separately (M0) from feature work so regressions are isolated.

## Aesthetic target (ferritefw.dev/features)

One dark theme, mono-first, device-like chrome (tokens read from their stylesheet):

- `--bg #07080a`, `--panel #0c0e12`, `--line #1a1f26`, `--text #e6e8eb`, `--sub #9aa3ae`, `--dim #6b7480`, `--faint #3a414a`, accent `--blue #4da3ff`, warn/peak `--amber #f0b44c`.
- Fonts: JetBrains Mono (data/UI/body), Barlow 500/600 (display/brand). Bundle woff2 locally (OFL) so monitor/offline works without CDN.
- Density, hairline 1px borders, flat panels (no gradients, no rounded-lg cards), tiny uppercase mono labels, terse verbs ("Add reading", "Scan"), fixed bottom key/status bar showing next actions.

## Data model

Fresh migrations; keep models/tables named as today where sensible.

- **users**: add `locale` (default `en`), `monitor_token_digest` (SHA256, unique), `monitor_token_hint` (prefix shown in UI), `currency` (default `EUR`). Rotate monitor token from Settings.
- **utility_types**: add `slug` (electricity/gas/water), `icon`/accent not needed (slug → color/icon in helper), `name` stays but display via i18n key `utility_types.<slug>` when slug present; keep user-creatable types for custom ones. Unit per utility default.
- **meters** (new): `user_id`, `utility_type_id`, `name`, `slug` (unique per user), `reading_mode` enum `cumulative` / `interval` (cumulative meter index vs direct usage), `unit` (defaults from utility), `active` bool, `last_recorded_at`, `last_value`. One site → no sites table.
- **consumptions** (raw readings): add `meter_id` (backfill: one default meter per user+utility, attach legacy rows), rename/replace `reading_date` with `recorded_at` datetime (backfill midnight), increase `value` to `decimal(14,4)`, add `source` string enum (`manual`, `api`, `webhook`, `csv`, `json`, `knx`, `mqtt`), `raw_payload` jsonb. Unique index `(meter_id, recorded_at)` for idempotent upsert; keep date index. Drop `reading_date` after backfill.
- **ingestion_sources** (new): `user_id`, `name`, `kind` enum (`rest`, `webhook`, `csv`, `json`, `knxnet_ip`, `knx_bridge`, `mqtt`), `token_digest` + `token_hint` (for push sources; token revealed once at creation/rotation), `config` jsonb (webhook JSON paths, KNX gateway host/port + group address → meter + DPT, MQTT broker/topic/paths), `enabled`, `last_seen_at`, `last_error`. Has many `ingestion_events`.
- **ingestion_events** (new): `ingestion_source_id`, `status`, `readings_count`, `duplicates_count`, `error`, `payload` jsonb (truncated sample), timestamps. Source health/debug UI.
- **tariffs** (new): `user_id`, `utility_type_id`, `name`, `currency`, `price_per_unit`, `tier_brackets` jsonb (`[{up_to, price}]` optional), `fixed_charge_monthly`, `effective_from`, `effective_to`. Resolved by date for cost calc.

Legacy data migration: default meter per user/utility; `reading_date` → `recorded_at`; no data loss. `bin/rails db:migrate` handles both fresh and existing DBs.

## Ingestion adapters

All funnel through `Ingestion::ReadingUpserter` (find meter, normalize value, upsert on `(meter_id, recorded_at)`, update meter `last_recorded_at`, write `IngestionEvent`). Idempotent.

- **REST**: `POST /api/v1/readings`, `Authorization: Bearer <source token>`. Body `{ "readings": [{ "meter": "slug|id", "at": "iso8601", "value": 12.5 }] }`; response `{ accepted, duplicates, errors }`. `GET /api/v1/meters` for discovery.
- **Webhook**: `POST /api/v1/ingest/:token` with per-source JSON path mapping (value/at/meter paths via dot-path, no eval), so Node-RED/Home Assistant/generic gateways work without custom code. Returns same summary.
- **CSV / JSON import**: web UI upload (and `Ingestion::CsvImporter`/`JsonImporter` services) — column mapping, preview, dry-run, per-row error report; also usable as a source kind for history backfill.
- **KNX direct**: `Ingestion::KnxnetIpPoller` Solid Queue recurring job using `knx` gem (MIT, acaprojects/ruby-knx) — config: gateway host/port, group addresses → meter + DPT (DPT9/DPT1/DPT13 etc.), poll interval optional, or listen mode. Writes readings with `source: knx`.
- **KNX bridge**: parse mapped JSON from MQTT/HTTP KNX bridges (knxd, Home Assistant KNX, Node-RED) via webhook kind with path mapping; docs + example payload.
- **MQTT** (optional, config-gated): `Ingestion::MqttSubscriber` job using `mqtt` gem (MIT); broker URL/topic/paths in source config; disabled unless configured. Not needed for launch but shipped and tested with a stubbed client.

## Analytics, cost, forecast

Replace Ruby `group_by`/in-memory aggregation with SQL.

- `Analytics::UsageSeries`: converts raw readings to usage — interval meters bucket directly; cumulative meters compute positive deltas, skip/reset-handle meter wrap or negative jumps (log anomaly). Returns time-bucketed series (hour/day/week/month/year) in user timezone; gaps left empty (not interpolated).
- `Analytics::Statistics`: per meter/utility totals, avg/day, peak, previous-period comparison %, reading count, last reading age; SQL `date_trunc` rollups. Keep existing `Consumption.calculate_statistics*` semantics covered by specs during migration, then delegate to new service.
- `Analytics::Costs`: period usage × tariff in effect (tier brackets + fixed monthly charge pro-rated), per meter/utility/period.
- `Forecast::Projection`: pure Ruby, explainable.
  - Daily: exponential smoothing + linear trend (Holt) on daily usage; produce 7/30-day point forecast + residual σ band.
  - Monthly: linear regression on monthly totals; if ≥24 complete months, apply seasonal naive monthly ratio (Holt-Winters-style multiplicative seasonal indices); horizons 3/6/12 months. Expose metadata (`method`, `history_points`, `confidence`) so UI can say "low confidence / more data needed".
  - Skip current incomplete period for monthly fit; deterministic fixtures in specs.
- `Monitor::Snapshot`: builds full monitor JSON payload (KPIs, series, forecast, cost, last sync).

## API + Monitor

- Monitor token: per-account, SHA256 digest stored, prefix hint shown in Settings, rotate button. Read-only, no session needed.
- `GET /monitor/:token` → standalone layout (no app nav), full-bleed, auto-scaling for large displays: clock, per-utility tiles (current period total, avg/day, cost, delta vs prev), usage chart (30d/12m toggle), forecast panel (7d/30d, 3/6/12m + confidence), last sync indicator, offline/stale state.
- `GET /monitor/:token/data.json` polled every 60s (Stimulus `poll` controller; hidden when tab not visible), no Turbo Streams dependency required; solid_cable stays optional.
- PWA: enable existing `app/views/pwa/manifest.json.erb` + service worker (`display: fullscreen`, `background_color`/`theme_color #07080a`, icons), enable routes in `config/routes.rb` and manifest link in layout; cache shell + last snapshot. Screen Wake Lock API to prevent sleep; tips in README for Android tablet / Raspberry Pi Chromium kiosk.
- Security note: token in URL is read-only monitor scope only; can be rotated; no write API access; constant-time digest lookup; `Cache-Control: no-store`; avoid token leakage via referrer (`Referrer-Policy: no-referrer` on monitor layout).

## UI

- Tailwind 4 `@theme` design tokens (colors above, mono/display font families, hairline borders); bundle JetBrains Mono + Barlow woff2 in assets (ship OFL license files). Minimal custom component partials (panel, stat tile, label, button, table, field).
- App shell layout: top bar with brand + nav (`Dashboard`, `Readings`, `Meters`, `Sources`, `Tariffs`, `Settings`), locale switcher (EN/IT), user menu; bottom status/key bar with sync state + version; consistent flash notices.
- **Dashboard** (`/`): range presets (7d/30d/90d/12m/custom) + meter/utility filter; KPI tiles per utility with sparkline + delta; main chart using uPlot (npm, small canvas time-series lib, dark themed) showing usage + forecast dashed line/band; forecast summary panel; recent readings.
- **Readings**: paginated table, inline create/edit, filters, import dropzone (CSV/JSON preview → confirm), export CSV/JSON.
- **Meters**: CRUD, reading mode, unit, last record + sync status, per-meter mini stats.
- **Sources**: list with kind badge, last seen, last error, events drawer; creation wizard per kind with token reveal-once + copy; KNX/MQTT config forms; health banner when stale/error.
- **Tariffs**: CRUD with effective dates, price/tiers, fixed charge; monthly cost preview.
- **Settings**: account, locale, currency, monitor token rotate + link/copy, PWA install hint.
- **Auth screens** (Devise) restyled to match; Italian translations.
- All existing strings via `config/locales/en.yml` + `it.yml`; `rails-i18n` gem for Devise/date/number locale defaults; add `user.locale` + session locale switch.

## OSS hygiene & deployment

- `LICENSE` (MIT, copyright holder to confirm — use "Nexflow contributors" unless you give a name), rewrite `README.md` (features, screenshots, quickstart, ingestion recipes, monitor/kiosk guide, development), `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, `CHANGELOG.md`, GitHub issue/PR templates, update `.github/workflows` (rspec, rubocop, brakeman).
- `.env.example` updated (DATABASE_URL, SECRET_KEY_BASE, APP_HOST, default locale/currency, optional MQTT).
- `docker-compose.yml`: `app` (built Dockerfile; entrypoint runs `db:prepare`, serves via Thruster/Puma) + `worker` (Solid Queue) + `db` (postgres:17, volume), healthchecks, persistent storage volume. Kamal config retained; document Postgres accessory/DB env.
- Seeds: EN/IT-independent utility catalog via slug (Electricity, Gas, Water) + demo meter/readings generator for dev (`db:seed` flag) so screenshots and monitor can be evaluated empty or with sample data.

## Files to modify / add

- Root: `LICENSE`, `README.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, `CHANGELOG.md`, `.env.example`, `Gemfile`, `package.json`, `docker-compose.yml`, `Dockerfile`, `bin/docker-entrypoint`.
- Models: `app/models/{user,utility_type,consumption,meter,ingestion_source,ingestion_event,tariff}.rb`
- Services: `app/services/ingestion/{reading_upserter,csv_importer,json_importer,webhook_parser,knxnet_ip_poller,mqtt_subscriber}.rb`, `app/services/analytics/{usage_series,statistics,costs}.rb`, `app/services/forecast/projection.rb`, `app/services/monitor/snapshot.rb`
- Controllers: `app/controllers/{consumptions,settings,monitors,imports}_controller.rb`, `app/controllers/meters_controller.rb`, `app/controllers/ingestion_sources_controller.rb`, `app/controllers/tariffs_controller.rb`, `app/controllers/api/v1/{base,readings,meters,ingest}_controller.rb`
- Views: rewrite `app/views/layouts/application.html.erb`, `app/views/consumptions/*`, `app/views/devise/*`; new `app/views/meters/`, `ingestion_sources/`, `tariffs/`, `settings/`, `monitors/`, `imports/`, shared partials under `app/views/shared/`, `app/views/layouts/monitor.html.erb`, enable/update `app/views/pwa/*`.
- JS/CSS: `app/assets/stylesheets/application.tailwind.css` (tokens + components), `app/javascript/controllers/{chart,poll,kiosk,import,clipboard,filter}_controller.js`, `app/javascript/controllers/index.js`.
- Config: `config/routes.rb`, `config/application.rb`, `config/locales/en.yml` + `it.yml` + `devise.it.yml`, `config/initializers/content_security_policy.rb` (uPlot/fonts), `config/recurring.yml` (KNX poller).
- DB: new migrations under `db/migrate/`, `db/seeds.rb`.
- Specs: new request/model/service/system specs under `spec/`, plus fixtures/factories.

## Reuse

- `Consumption` scopes `by_utility_type`, `from_date`, `to_date` (`app/models/consumption.rb`) — adapt to `recorded_at`/meter instead of duplicating filtering.
- `Consumption.monthly_summary_data`/`format_monthly_summary` JSON shape — reuse/normalize as monitor/chart payloads.
- `calculate_statistics_with_date_range` semantics — port into `Analytics::Statistics`, keep specs green.
- Devise + `before_action :authenticate_user!` patterns for web; token auth helper for API/monitor (no Devise session).
- Existing Tailwind 4 + esbuild + Stimulus pipeline (`package.json`, `app/javascript/`), `bin/docker-entrypoint`, Kamal setup, `pwa` views, `Dockerfile` multi-stage.

## Impl phases

- [x] **M0 — Dependency/toolchain upgrades**: bundle/Gemfile.lock to latest Rails/Ruby/gems above, `rails app:update` review, `yarn up` deps, `.ruby-version` / `.node-version` / Dockerfile / Kamal updated, existing specs + rubocop + brakeman green.
- [x] **M1 — OSS + i18n**: LICENSE/README/CONTRIBUTING/CoC/SECURITY/CHANGELOG/templates/CI; `rails-i18n`, locale files EN/IT, user locale + switcher; `.env.example`.
- [ ] **M2 — Schema**: migrations for users/meters/consumptions/sources/events/tariffs; legacy backfill migration; seeds; models + validations + specs.
- [ ] **M3 — Design system + shell**: Tailwind tokens, bundled fonts, shared partials, app shell layout, restyled Devise + dashboard + readings CRUD.
- [ ] **M4 — Analytics + charts**: `Analytics::UsageSeries`, `Statistics`; uPlot chart controller; dashboard KPIs/chart/filters; replace old stats code.
- [ ] **M5 — Ingestion**: `ReadingUpserter`, REST + webhook endpoints, token auth, CSV/JSON import UI, Sources UI + events/health, KNXnet/IP poller (knx gem) + recurring job, KNX bridge mapping docs, optional MQTT subscriber; request/service specs.
- [ ] **M6 — Costs + forecast**: Tariffs CRUD, `Analytics::Costs`, `Forecast::Projection` (daily + monthly seasonal), dashboard forecast panels + cost tiles; specs with deterministic series.
- [ ] **M7 — Monitor**: token management in Settings, `MonitorsController` HTML + JSON, monitor layout, poll/kiosk controllers, PWA manifest/service worker, Wake Lock, docs for kiosk devices; request specs for token access/rotation.
- [ ] **M8 — Deploy + polish**: `docker-compose.yml`, entrypoint/db:prepare, Kamal notes, Docker build check, README screenshots, RuboCop/Brakeman clean, full test pass.

## Verification

- `bundle outdated` clean for declared constraints; `bin/rails about` shows Ruby 4.0 / Rails 8.1.4.1; existing specs green after M0 upgrade.
- `bin/rails db:migrate` on empty DB and on a DB with legacy consumptions (backfill produces default meter, recorded_at, no row loss); `db:seed`.
- `bundle exec rspec` (model, service, forecast determinism, API/webhook auth + dedupe, CSV importer, monitor token access/rotation) and `bundle exec rubocop`, `bin/brakeman`.
- Manual: signup → meter (interval + cumulative) → manual reading → create REST source, `curl -X POST /api/v1/readings` with token (accept, duplicate upsert, invalid payload errors) → webhook with dot-path mapping → CSV import preview/confirm → KNX poller tested against stub gateway/dry-run mapping → tariff cost check → dashboard KPIs/chart/forecast on seeded demo data → `/monitor/<token>` in fullscreen on tablet resolution, auto-refresh, stale indicator, token rotate invalidates old URL → locale switch EN/IT across screens.
- `docker compose up --build` brings app + worker + db healthy; `bin/rails test`/CI workflow green.
