---
title: Site architecture
description: How this website is built — Phoenix without a database, markdown guides, asciinema casts, the embedded telemetry demo, and the CI/build pipeline.
section: Reference
order: 20
repo: https://github.com/TimelessMetrics/timeless_website
---

# Site architecture

This site (`timeless_website`) is a deliberately small Phoenix application.
It has **no Ecto repo, accounts, sessions, chat, or admin surface**; all public
content is files in the release and all telemetry runs through the embedded
Timeless stack it documents.

## Moving parts

| Piece | Location | Role |
|---|---|---|
| Phoenix app | `lib/timeless_website` | Supervision tree, docs loader, demo traffic |
| Web layer | `lib/timeless_website_web` | Controllers, templates, layout, router |
| Guides | `priv/docs/*.md` | Markdown guides with YAML-like front matter |
| Recordings | `priv/static/casts/*.cast` | Asciinema v2 recordings |
| Player | `priv/static/vendor/asciinema-player/` | Vendored asciinema-player 3.19.0 |
| Cast scripts | `scripts/casts/`, `scripts/record_casts.sh` | Reproducible recordings |
| Telemetry demo | `TimelessPhoenix` + `DemoTraffic` | Public `/dashboard` with real signals |
| Deploy | `Dockerfile`, `deploy/` | Podman Compose, Caddy, systemd |

## Documentation pipeline

`TimelessWebsite.Docs` reads `priv/docs/*.md` at request time:

1. Front matter (`title`, `description`, `section`, `order`, `repo`,
   `docs_url`) is parsed by a tiny `key: value` splitter; no YAML dependency.
2. A leading `# Heading` is stripped because the page header already renders
   the title.
3. `{{cast:id}}` lines become `<figure class="cast-figure">` elements with a
   `.cast-player[data-cast]` container; the player is created lazily as it
   enters the viewport.
4. Markdown is rendered with MDEx (tables, autolinks, strikethrough, task
   lists, footnotes) and trusted raw HTML is allowed.
5. `TimelessWebsite.Casts` holds metadata for the gallery and validates that
   every cast has a file and a guide (covered by tests).

Sections are ordered: Start Here, SQLite & libSQL, Phoenix Suite, Accounting,
Reference. The docs index groups guides by section; the client-side search
filters cards on title/description/section. Each guide gets a generated TOC
from its `h2`/`h3` headings.

## Asciinema recordings

Every feature recording is a real terminal session produced by a script in
`scripts/casts/` and captured with `asciinema rec -f asciicast-v2` at 110×30.
`scripts/record_casts.sh` records all of them. SQLite demos drive an
interactive `sqlite3` through `scripts/casts/pty_drive.py`; Elixir demos run
against the local `timeless_*` packages; accounting demos use temporary data
directories so they never touch the host's real store.

The player is vendored (JS, CSS, license) so the site does not depend on a CDN.
Cards show a poster frame (`npt:0:01`) and load the player only when near the
viewport.

## Telemetry and the public dashboard

`TimelessWebsite.Application` starts `{TimelessPhoenix, data_dir: ...}` with
the embedded libSQL stores for:

- **metrics** — `TimelessWebsiteWeb.Telemetry.metrics/0` exposes
  `TimelessPhoenix.DefaultMetrics.all/0`; the reporter stores Phoenix, VM,
  LiveView, and Timeless engine metrics.
- **logs** — Logger output is captured by TimelessLogs.
- **spans** — Phoenix/Bandit OpenTelemetry instrumentation exports to
  TimelessTraces.

`TimelessWebsite.DemoTraffic` sends a real HTTP request to `/internal/demo`
every two seconds (weighted: ok, created, slow, not_found, error). The route
is internal-only: the reverse proxy blocks `/api/demo` and `/internal/demo`
publicly, the controller requires a random per-boot token sent by the
generator, and access logging is suppressed for the route. The controller logs
structured messages and returns the matching status, so endpoint telemetry,
spans, and logs are all produced by real requests. Set `DEMO_TRAFFIC=false` to
disable it.

The router mounts `timeless_phoenix_dashboard "/dashboard"` with
`allow_destructive_actions: false`, producing the LiveDashboard home with
historical charts plus the Timeless, Logs, and Traces pages. It is public and
read-only.

## Front-end

- Tailwind CSS 4 plus custom CSS variables in `assets/css/app.css`.
- Deep-space dark theme: radial gradients, subtle dot grid, indigo/violet
  accents, glass cards, responsive breakpoints, reduced-motion support, skip
  link and focus-visible outlines.
- `assets/js/app.js` keeps the Phoenix LiveSocket (needed by LiveDashboard),
  lazily creates asciinema players, powers docs search, the examples category
  filter, the table of contents, and code copy buttons.
- Root layout emits canonical, Open Graph, and Twitter card metadata plus a
  static 1200×630 `og-image.png`.

## Errors, sitemap, SEO

`ErrorHTML` embeds `404.html.heex` and `500.html.heex`; `config.exs` configures
`render_errors` with the same root and app layouts so error pages keep the site
chrome. `/sitemap.xml` is generated from the home page, `/docs`, `/examples`,
and every guide; `priv/static/robots.txt` points to it.

## Build and checks

```bash
mix setup
mix phx.server
mix format --check-formatted
mix compile --warnings-as-errors
mix test
```

CI runs the last three on pushes and pull requests. Production is a
`mix release` image (`Dockerfile`) with one persistent `/observability` volume;
telemetry stores are not baked into the image.
