---
title: TimelessStack
description: The all-in-one observability container — ports, quick start, data plane architecture, retention defaults, and operations.
section: Phoenix Suite
order: 40
repo: https://github.com/TimelessMetrics/timeless_stack
---

# TimelessStack

**All-in-one observability container.**

TimelessStack bundles TimelessMetrics, TimelessLogs, TimelessTraces, and
TimelessUI into a single deployable image, backed by the Rust data plane and
libSQL databases. It is the path for a central telemetry destination shared by
many applications.

{{cast:stack-overview}}

## Ports

| Port | Service |
|---|---|
| 5556 | TimelessUI (Phoenix web dashboard) |
| 8428 | TimelessMetrics (Prometheus-compatible HTTP) |
| 9428 | TimelessLogs (log ingestion/query HTTP) |
| 10428 | TimelessTraces (OTLP + Jaeger-compatible HTTP) |

## Quick start

### Container (recommended)

```bash
timeless_secret_key_base="$(openssl rand -base64 64)"

podman pull ghcr.io/awksedgreep/timeless-stack:latest

podman run -d \
  --name timeless-stack \
  -e SECRET_KEY_BASE="$timeless_secret_key_base" \
  -p 5556:5556 \
  -p 8428:8428 \
  -p 9428:9428 \
  -p 10428:10428 \
  -v timeless_data:/data \
  --health-cmd "curl -fsS http://localhost:8428/live && curl -fsS http://localhost:9428/live && curl -fsS http://localhost:10428/live && curl -fsS http://localhost:5556 >/dev/null" \
  --health-interval 30s \
  --health-timeout 5s \
  --health-start-period 15s \
  --health-retries 3 \
  ghcr.io/awksedgreep/timeless-stack:latest
```

All data lives under `/data`: metrics, logs, traces, and the UI database.
Mount a volume to persist it across restarts.

### Filesystem note

Put the `/data` volume on a filesystem that overwrites in place (ext4, xfs), or
on btrfs with copy-on-write disabled for the volume directory. On rootless
podman the directory is the volume's `_data`:

```bash
podman volume create timeless_stack_data
chattr +C "$(podman volume inspect timeless_stack_data --format '{{.Mountpoint}}')"
```

`chattr +C` must be set while the directory is empty, before first start. On
btrfs with CoW, the metrics database fragments into one extent per page and the
writer stalls for seconds under maintenance load. See the repository's
`docs/telemetry_data_plane_operations.md`.

### Performance note

Under rootless podman, published ports go through pasta user-mode forwarding,
costing ~13–18% of peak ingest throughput at saturation. For ingest-heavy
deployments use `--network=host` and drop the `-p` flags (the stack binds
5556/8428/9428/10428 directly). Under sustained heavy ingest, also set a
generous stop timeout (`--stop-timeout 120` or `TimeoutStopSec=` in a Quadlet)
so the shutdown flush completes. The Podman health probe is configured at
container creation because the OCI image format has no image-level health
check field.

## Data plane architecture

The production data plane is three supervised, signal-specific Rust API
processes backed by the public `timeless-sqlite` extension. Phoenix remains the
control plane: sessions, token issuance, authorization policy, tenancy, Canvas,
dashboards, poller policy, cluster administration, and UI state.

TimelessStack is a thin orchestration layer. Each Rust process exclusively owns
its libSQL database, and Phoenix clients do not open SQLite connections to the
telemetry databases. Startup detects or converts legacy storage before a child
becomes ready. On normal shutdown the logs producer drains first, then each
owner receives `SIGTERM`, flushes accepted work, checkpoints, and exits.

The exact API/query surface, limits, ownership boundary, and rollback procedure
are frozen in `docs/telemetry_data_plane_compatibility.md`; operations
(migration, backup, restore, rollback, cleanup) are in
`docs/telemetry_data_plane_operations.md`.

### Configuration defaults

```elixir
config :timeless_metrics, data_dir: "/data/metrics", port: 8428
config :timeless_logs, storage: :disk, data_dir: "/data/logs", http: [port: 9428]
config :timeless_traces, storage: :disk, data_dir: "/data/traces", http: [port: 10428]
```

The stack defaults `TIMELESS_DATA_PLANE=rust`.

## Data retention defaults

| Engine | Default retention | Size limit |
|---|---|---|
| Metrics (raw) | 90 days | none |
| Metrics (daily rollup) | 365 days | none |
| Logs | 90 days | 2 GB |
| Traces | 90 days | 1 GB |

Override in `config/config.exs` or `config/runtime.exs`:

```elixir
config :timeless_logs,
  retention_max_age: 180 * 86_400,
  retention_max_size: 4_294_967_296,
  retention_check_interval: 300_000

config :timeless_traces,
  retention_max_age: 30 * 86_400,
  retention_max_size: 2_147_483_648

config :timeless_metrics,
  raw_retention_seconds: 180 * 86_400,
  daily_retention_seconds: 730 * 86_400
```

Environment overrides: `LOGS_RETENTION_AGE`, `LOGS_RETENTION_SIZE`,
`TRACES_RETENTION_AGE`, `TRACES_RETENTION_SIZE`. Setting a max age or size to
`nil` disables that limit.

## Metrics index cache

The metrics service reads its index from the database and keeps a bounded cache
of series identities and repeated selections. `TIMELESS_METRICS_INDEX_CACHE`
(e.g. `64MB`) bounds it; unset, a store keeps its existing setting, which for a
stack-created store is `unbounded` (about 48 bytes per series). Before data
plane 0.9.0 the whole index was held in memory; 0.9.0 builds persistent
indexes in the database on first start and starts with far less memory.

## Health checks

Each ingestion service exposes a `/health` endpoint. The UI is a normal Phoenix
app on 5556. Use the health endpoints in your container health probe as shown
above.

## From source

Requires sibling repos checked out side-by-side: `timeless_stack`,
`timeless_metrics`, and `timeless_ui`.

```bash
git clone https://github.com/TimelessMetrics/timeless_stack
git clone https://github.com/TimelessMetrics/timeless_metrics
git clone https://github.com/TimelessMetrics/timeless_ui

cd timeless_stack
mix deps.get
mix assets.setup
mix assets.deploy
mix phx.server
```

### Building the container locally

From the parent directory containing the repos, using a published
timeless-sqlite release tag (the data plane is downloaded and checksum-verified,
not built from source):

```bash
podman build --ignorefile timeless_stack/.containerignore \
  -t timeless-stack -f timeless_stack/Containerfile \
  --build-arg TARGETARCH=amd64 \
  --build-arg TIMELESS_BUILD_RELEASE=v0.9.0 \
  .
```

See the repository README and `docs/` for release and operations details.
