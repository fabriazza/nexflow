# Changelog

All notable changes to this project are documented here. Format inspired by [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

### Added
- MIT license and open-source docs (README, CONTRIBUTING, CODE_OF_CONDUCT, SECURITY, issue/PR templates).
- English and Italian locales with in-app language switcher.
- Meters per utility with interval and cumulative reading modes (cumulative meters are diffed into usage).
- Ingestion sources: REST API (`POST /api/v1/readings`, `GET /api/v1/meters`), generic webhook with JSON dot-path mapping, CSV/JSON import with preview and confirm, KNXnet/IP direct polling (UDP tunneling + DPT decoding), KNX bridge webhook mapping, optional MQTT subscriber.
- Source management UI with token reveal-once/rotation, health, last error and ingestion events.
- Analytics: SQL usage series (hour/day/week/month/year), per-utility totals, averages, peaks, previous-period comparison.
- Tariffs with flat or tiered pricing, fixed monthly charge, effective dates; cost calculation with pro-rated fixed charges.
- Forecasts: Holt linear trend for daily horizons (7/30 days) and linear regression with multiplicative seasonal indices for monthly horizons (3/6/12 months), with confidence levels.
- Dark Ferrite-inspired design system (JetBrains Mono/Barlow bundled locally), app shell, dashboard charts with uPlot, redesigned readings and meters CRUD.
- Home monitor: read-only token URL, standalone fullscreen layout, 60s polling snapshot API, PWA manifest + service worker, stale/offline status, screen wake lock, kiosk docs.
- Settings: account preferences, locale/currency, monitor token rotation.
- Docker Compose stack (app, Solid Queue worker, PostgreSQL 18), Kamal deployment notes, demo seeds (`NEXFLOW_DEMO=1`).

### Changed
- Upgraded toolchain: Ruby 4.0.10, Rails 8.1.4.1, Devise 5, Turbo 2, rspec-rails 8, Node 24 LTS, latest gems/JS.
- Readings are deduplicated on meter + timestamp and stored with source metadata/raw payload.
- Legacy `reading_date`/`utility_type` readings are migrated to per-utility meters without data loss.

### Notes
- KNXnet/IP tunneling and cEMI encoding/decoding are implemented in-app (`Ingestion::KnxnetIpClient`, `Ingestion::Cemi`) because the `knx` gem only builds datagrams and references the removed `Fixnum` constant on Ruby >= 3.2.
