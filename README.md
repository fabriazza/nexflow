# Nexflow

Self-hosted utility consumption tracker: manual readings and IoT ingestion (REST, webhook, CSV/JSON, KNXnet/IP, KNX bridge, optional MQTT), analysis, costs, statistical forecasts, English/Italian UI and a fullscreen home-monitor view.

MIT licensed. One site, many meters (electricity, gas, water, or custom utilities).

## Features

- **Readings**: manual entry, interval or cumulative meter modes (cumulative meters are diffed into usage automatically), deduplicated on meter + timestamp.
- **Ingestion sources**
  - REST API with per-source bearer token (`POST /api/v1/readings`).
  - Generic webhook with JSON dot-path mapping (`POST /api/v1/ingest/:token`).
  - CSV / JSON import with preview and per-row errors.
  - KNXnet/IP direct polling (`knx` gem).
  - KNX bridge payloads (knxd, Home Assistant, Node-RED) via webhook mapping.
  - Optional MQTT subscriber (config-gated).
- **Analytics**: usage series in day/week/month/year buckets, totals, averages, peaks, previous-period deltas, source health/events.
- **Costs & tariffs**: flat or tiered prices, fixed monthly charge, effective dates, EUR default and per-user currency.
- **Forecast**: explainable Holt trend for daily horizons (7/30 days) and linear regression with optional monthly seasonality for 3/6/12 months, plus confidence band.
- **Home monitor**: read-only token URL, fullscreen PWA, auto-refresh, clock, per-utility tiles, chart, forecast and cost. Works on a tablet or wall display.
- **UI**: dark terminal-inspired theme (JetBrains Mono / Barlow), responsive, English and Italian.

## Quick start (Docker Compose)

```bash
cp .env.example .env
# set SECRET_KEY_BASE (bin/rails secret) and RAILS_MASTER_KEY (config/master.key or your own)
docker compose up --build
```

Nexflow bundles PostgreSQL 18, the web app and the Solid Queue worker. Data lives in named volumes (`db_data`, `storage`). Open <http://localhost:3000>, create an account, add meters/tariffs, then a source to ingest data.

## Deploy with Kamal

`config/deploy.yml` and `.kamal/` are ready for Kamal 2. Provide a PostgreSQL instance (for example the Kamal accessory shown in `config/deploy.yml` comments or an external DB) and set `DATABASE_URL`, `RAILS_MASTER_KEY` and `SECRET_KEY_BASE`. Run `bin/kamal setup` / `bin/kamal deploy`.

## Local development

Requirements: Ruby (`.ruby-version`), Node.js (`.node-version`), PostgreSQL, optionally Overmind.

```bash
bundle install
yarn install
bin/rails db:create db:migrate db:seed
bin/dev            # or: overmind s
```

Seeds create the utility catalog (Electricity, Gas, Water) and a demo user with sample meters/readings when `NEXFLOW_DEMO=1` or in development (see `db/seeds.rb`).

Checks:

```bash
bundle exec rspec
bin/rubocop
bin/brakeman --no-pager
```

## Ingestion

### REST

Create a source (kind **REST API**) in _Sources_, copy the token shown once, then:

```bash
curl -X POST http://localhost:3000/api/v1/readings \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"readings":[{"meter":"electricity","at":"2025-01-15T10:00:00Z","value":12.5}]}'
```

Response: `{"accepted":1,"duplicates":0,"errors":[]}`. Re-sending the same `meter` + `at` is a no-op (idempotent). `GET /api/v1/meters` lists meter slugs with the same token.

### Webhook

Create a **Webhook** source with JSON dot-path mapping (`value_path`, `at_path`, `meter_path`; defaults `value`, `at`/`timestamp`, `meter`). Then POST a payload to `/api/v1/ingest/:token`:

```bash
curl -X POST http://localhost:3000/api/v1/ingest/$TOKEN \
  -H "Content-Type: application/json" \
  -d '{"meter":"electricity","at":"2025-01-15T10:00:00Z","value":12.5}'
```

Arrays are supported with paths such as `readings.0.value` or by posting an array of objects (mapping is applied to each item).

### CSV / JSON import

Use _Readings → Import CSV / JSON_. CSV columns: `meter, recorded_at (or date), value`, optional header. JSON: array of `{ "meter": "slug", "at": "ISO8601", "value": 12.5 }`. Preview shows valid rows, duplicates and errors before confirming.

### KNXnet/IP direct

Create a **KNXnet/IP gateway** source. Config JSON:

```json
{
  "host": "192.168.1.10",
  "port": 3671,
  "poll_interval_seconds": 60,
  "group_addresses": [
    { "address": "1/2/3", "meter": "electricity", "dpt": "14.056" }
  ]
}
```

The recurring Solid Queue job polls the listed group addresses and writes readings with `source: knx`. Common DPTs (`1.x`, `9.x`, `13.x`, `14.x`) are decoded. For pushes instead of polling, use a KNX bridge.

### KNX bridge

Use a **KNX bridge** source with JSON path mapping matching your bridge output (knxd, Home Assistant KNX, Node-RED). Example payload:

```json
{ "address": "1/2/3", "value": 1234.5, "timestamp": "2025-01-15T10:00:00Z" }
```

Map `meter_path`, `value_path`, `at_path` and optionally `address_map` (`{"1/2/3":"electricity"}`) in the source config.

### MQTT (optional)

MQTT is disabled unless configured. Create an **MQTT (optional)** source with broker URL, topic and JSON path mapping; the broker URL comes from the source config or `NEXFLOW_MQTT_URL`. The subscriber runs as a background job and is stubbed in tests.

## Home monitor

1. Open _Settings_ and rotate/copy the monitor URL (`/monitor/<token>`).
2. Open it in Chrome/Edge/Safari on the display, install it as a PWA (manifest `display: fullscreen`), and allow fullscreen. The page requests a screen wake lock where supported.
3. For a Raspberry Pi wall display, launch Chromium in kiosk mode:

```bash
chromium --kiosk --noerrdialogs --disable-infobars http://nexflow.local:3000/monitor/<token>
```

The page polls its JSON snapshot every 60 seconds, keeps the last snapshot cached in the service worker, and shows a stale indicator if updates fail. The token is read-only and can be rotated at any time; rotating invalidates the old URL immediately. `Cache-Control: no-store` and `Referrer-Policy: no-referrer` are applied to monitor responses.

## Configuration

See `.env.example`. Notable variables:

| Variable | Default | Purpose |
|---|---|---|
| `SECRET_KEY_BASE` | — | Rails secret (required in production) |
| `RAILS_MASTER_KEY` | — | Decrypts credentials |
| `APP_HOST` / `APP_PORT` | `localhost` / `3000` | URLs |
| `NEXFLOW_DEFAULT_LOCALE` | `en` | `en` or `it` |
| `NEXFLOW_DEFAULT_CURRENCY` | `EUR` | Default currency for tariffs/cost |
| `NEXFLOW_MQTT_URL` | blank | Optional MQTT broker URL |

## License

MIT — see [LICENSE](LICENSE).
