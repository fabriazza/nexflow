# Security Policy

## Supported versions

Only the latest released version of Nexflow receives security updates.

## Reporting a vulnerability

Please report vulnerabilities privately using GitHub's "Report a vulnerability" (Security → Advisories) feature on the repository. Do not open a public issue.

Include steps to reproduce, affected version, and impact. We will acknowledge the report within a few days and coordinate a fix and disclosure.

## Self-hosting notes

- Nexflow stores monitor and ingestion tokens as SHA-256 digests. Tokens are revealed only once when created or rotated.
- The monitor URL grants read-only access to one account's data; rotate its token from Settings if the URL leaks.
- Always serve Nexflow over HTTPS in production (`config.force_ssl = true`), set a strong `SECRET_KEY_BASE`/`RAILS_MASTER_KEY`, and keep PostgreSQL private.
- MQTT and KNX gateways should be reachable only on trusted networks.
