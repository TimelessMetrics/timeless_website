# Deploying Timeless Website

Podman container for the Phoenix app, Caddy for HTTPS and reverse proxy, systemd
to manage both. The app has no relational database: documentation and asciinema
recordings ship in the release, and the embedded Timeless telemetry stores live
in a single persistent volume (`/observability`).

## Prerequisites

- Debian Trixie server
- DNS A record for `timelessmetrics.com` pointing to the server
- Ports 80 and 443 open

## 1. Install Caddy and Podman

```bash
sudo apt update && sudo apt install -y caddy podman podman-compose
```

## 2. Clone the repo

```bash
sudo git clone https://github.com/TimelessMetrics/timeless_website.git /opt/timeless_website
```

## 3. Configure the app

```bash
cd /opt/timeless_website/deploy
sudo cp .env.example .env
sudo vi .env
```

Set:

- `PHX_HOST=timelessmetrics.com`
- `SECRET_KEY_BASE=` — generate with `mix phx.gen.secret` or
  `openssl rand -base64 64`
- `DEMO_TRAFFIC=true` keeps the public dashboard populated with demo requests

> **Prebuilt image:** GitHub Actions publishes
> `ghcr.io/timelessmetrics/timeless_website:latest` on pushes to `main`. The
> compose file has both `image` and `build`; the procedure below builds on the
> server, or you can `sudo podman-compose pull` and run the published image.
> Every published image is smoke-tested against `/health`, `/`, `/docs`, and a
> cast asset in the container workflow.

## 4. Build and start the app

```bash
cd /opt/timeless_website/deploy
sudo podman-compose up -d --build
```

The deployment uses one named Podman volume with a fixed name:
`timeless_website_observability_data` (mounted at `/observability`). It holds
the metrics, logs, and traces stores and survives container rebuilds and
`podman-compose down`. Do not use `podman-compose down -v` unless you intend to
delete the telemetry history.

## 5. Set up Caddy

```bash
sudo cp /opt/timeless_website/deploy/Caddyfile /etc/caddy/Caddyfile
sudo systemctl reload caddy
```

Caddy provisions a TLS certificate from Let's Encrypt and redirects HTTP to
HTTPS.

## 6. Enable the app service

```bash
sudo cp /opt/timeless_website/deploy/timeless-website.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now timeless-website
```

## Deploying an update

The same rule as before applies: build first while the old app serves, then let
systemd swap containers.

```bash
# 1. On your machine: update code/docs/casts, run mix test, commit, push.
# 2. On the server:
cd /opt/timeless_website && sudo git pull --ff-only
cd deploy && sudo podman-compose build   # old app still serving
sudo systemctl restart timeless-website  # unit swaps to the fresh image

# 3. Verify:
sudo systemctl is-active timeless-website
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:5880/health
curl -s -o /dev/null -w '%{http_code}\n' https://timelessmetrics.com/
curl -s -o /dev/null -w '%{http_code}\n' https://timelessmetrics.com/dashboard/home
```

Deploying an update is the only procedure; do not run `podman-compose up` or
`down` by hand while the unit is active.

## Managing the deployment

```bash
sudo systemctl status timeless-website
sudo systemctl status caddy
sudo journalctl -u timeless-website -f
sudo journalctl -u caddy -f
```

## Backups

Archive the telemetry volume before major upgrades:

```bash
sudo tar -C /var/lib/containers/storage/volumes/timeless_website_observability_data/_data \
  -cf timeless_website_observability_data.tar .
```

The telemetry history is disposable if you only care about the dashboard
(remove `DEMO_TRAFFIC` or clear the volume), but keep backups if you want
historical charts to survive a rebuild.
