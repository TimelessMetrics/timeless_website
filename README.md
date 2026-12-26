# Timeless Website

The public website for the Timeless family: **compressed metrics, logs, and
traces inside SQLite/libSQL**, the embedded Elixir/Phoenix stack, and process
accounting for Linux and the BEAM.

This project replaces the previous `timeless_web` site with a smaller, focused
Phoenix application:

- **No database, accounts, chat, or admin surface** — content is markdown files
  and terminal recordings shipped in the release.
- **Dark, modern UI** built with Tailwind CSS 4 and custom CSS.
- **Full documentation** for every project in the family, written from each
  repository's docs, plus a site architecture guide.
- **19 asciinema recordings** covering SQLite, metrics, logs, traces, Phoenix,
  the stack, and accounting.
- **A public example dashboard** at `/dashboard` powered by the same
  `timeless_phoenix` stack it documents, with live demo traffic.
- **SEO and accessibility** — canonical/Open Graph/Twitter metadata with a
  generated OG card, sitemap, custom themed 404/500 pages, skip link, focus
  states, and mobile-friendly layout.
- **CI** — GitHub Actions runs formatting, warnings-as-errors compile, and the
  test suite.

## Project layout

```
assets/                     Tailwind/CSS and site JS (asciinema players, search, TOC)
config/                     Phoenix config (no Ecto/Repo)
lib/timeless_website/
  docs.ex                   Markdown loader, front matter, {{cast:id}} embeds
  casts.ex                  Metadata for the asciinema gallery
  projects.ex               The Timeless project family
  demo_traffic.ex           Periodic real HTTP requests for the public dashboard
lib/timeless_website_web/
  controllers/              Home, docs, examples, demo API
  templates/                HEEx views for the landing page, docs, examples
priv/docs/                  The guides (markdown + front matter)
priv/static/casts/          Recorded asciinema v2 .cast files
priv/static/vendor/         Vendored asciinema-player 3.19.0 (MIT/Apache-2.0)
scripts/casts/              Reproducible scripts that record each cast
scripts/record_casts.sh     Re-record every cast
deploy/                     Podman Compose, Caddy, systemd unit, deployment guide
Dockerfile                  Production release image
```

## Development

```bash
mix setup          # deps, tailwind/esbuild binaries, assets
mix phx.server     # http://localhost:4000
mix test
```

Requirements: Elixir 1.18+ / OTP 27+ (tested on Elixir 1.20 / OTP 29), a
SQLite CLI with extension loading for the SQL demos, and asciinema 3.x for
re-recording casts. The Rust NIFs are distributed precompiled via Hex; no Rust
toolchain is needed to build the site.

### What runs in the app

`TimelessWebsite.Application` starts `TimelessPhoenix` with three embedded
libSQL stores under `OBSERVABILITY_DATA_DIR` (default `priv/observability`):

- `metrics/` — `TimelessMetrics` with the Phoenix + VM telemetry reporter
- `logs/` — `TimelessLogs` capturing Logger output
- `spans/` — `TimelessTraces` capturing OpenTelemetry spans from Phoenix and
  manual spans

The router mounts the public LiveDashboard at `/dashboard` with the Timeless
metrics, logs, and traces pages. `TimelessWebsite.DemoTraffic` sends real HTTP
requests to `/api/demo` every two seconds (`ok`, `created`, `slow`,
`not_found`, `error`) so the dashboard always has recent data. Disable it with
`DEMO_TRAFFIC=false`.

## Editing documentation

Guides live in `priv/docs/*.md` with simple front matter:

```markdown
---
title: TimelessMetrics
description: One-line summary shown on the docs index and home page.
section: SQLite & libSQL
order: 20
repo: https://github.com/TimelessMetrics/timeless_metrics
docs_url: https://hexdocs.pm/timeless_metrics
---

# TimelessMetrics

...markdown...
```

Place `{{cast:cast-id}}` on its own line to embed an asciinema player in the
guide. Sections are ordered `Start Here`, `SQLite & libSQL`, `Phoenix Suite`,
`Accounting`, `Reference`.

## Asciinema recordings

Each recording has an entry in `lib/timeless_website/casts.ex` and a `.cast`
file in `priv/static/casts/`. To re-record all of them:

```bash
bash scripts/record_casts.sh
```

The cast scripts use the local repositories (`~/Documents/elixir/timeless/...`)
by default; override with `TIMELESS_SQLITE_DIR` (the old `TIMELESS_LIBSQL_DIR` is
still accepted), `TIMELESS_BEAM_ACCT_DIR`, and `TIMELESS_ACCT_DIR`. Individual scripts are in `scripts/casts/` and can be run
directly (they are what `record_casts.sh` passes to `asciinema rec`).

## Deployment

See [deploy/DEPLOYMENT.md](deploy/DEPLOYMENT.md). The app is deployed as a
Podman Compose container behind Caddy at `timelessmetrics.com`, with one
persistent telemetry volume (`/observability`).
