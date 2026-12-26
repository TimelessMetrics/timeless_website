---
title: timeless_linux
description: A modern, embedded sar for Linux — local-first flight recorder capturing host metrics, process activity, and logs into an embedded Timeless database. Currently in the design phase.
section: Accounting
order: 30
repo: https://github.com/TimelessMetrics/timeless_linux
---

# timeless_linux

**A modern, embedded `sar` for Linux.** _Status: design phase._

> Timeless Linux is in the design phase. The repository currently contains the
> design documents (`README.md`, `COLLECTION.md`, `ROADMAP.md`); there is no
> installable collector yet. For a working Linux accounting tool today, use
> [timeless-acct](/docs/acct-linux).

## Vision

Timeless Linux is a local-first system flight recorder. It continuously
captures host metrics, process activity, and system logs into an embedded
Timeless database so operators can rewind a machine and understand what
happened before an incident.

The collector is designed for any Linux system. Servers are the primary
operational use case; Omarchy is the first desktop integration and Timeless
Canvas is the planned interactive rewind experience.

Debian and Arch Linux are the initial first-class distribution targets. The
same core recorder, schema, and query behavior must work on both; only
packaging and narrowly isolated platform adapters may differ.

## Goals

- Explain CPU, memory, pressure, disk, network, and process activity over time.
- Correlate system metrics, journald records, process samples, and lifecycle
  events.
- Run continuously with predictable CPU, memory, and disk usage.
- Keep all data on the machine by default.
- Provide stable query views for SQL, scripts, and third-party tools.
- Offer a useful headless CLI as well as a visual Canvas timeline.

## Privacy and data ownership

Timeless Linux does not upload telemetry. Collection, queries, retention, and
the UI operate locally. A user may independently back up or replicate the
database or WAL to infrastructure they control, but remote transport is not a
responsibility of this project.

Sensitive fields such as process arguments, paths, usernames, and window titles
will be minimized or redacted by default. Privileged and desktop-context
collection will require explicit opt-in.

## Planned architecture

```text
/proc, /sys, PSI, cgroups  ─┐
journald                    ├── timeless-linux recorder ── embedded Timeless DB
process sampling            │                                  │
system/desktop events      ─┘                         CLI / SQL / Canvas
                                                                 │
                                                        Omarchy integration
```

The recorder will be independent of any desktop environment. Omarchy support
provides installation and lifecycle integration, recording status, and a
convenient route into the Canvas rewind workspace; it will not own collection.

## Initial scope

- Host metrics from procfs, sysfs, PSI, and cgroups.
- Sampled per-process CPU, memory, and I/O activity.
- Journald ingestion with durable cursor checkpoints.
- Boot, shutdown, suspend, resume, and update events.
- Retention rules and hard storage budgets.
- systemd service, local control interface, and CLI.
- A correlated system timeline in Timeless Canvas.
- An Omarchy launcher and recording-status integration.
- Resource-usage, write-amplification, and compression benchmarks.

Exact process lifecycle tracing through eBPF, audit, or process accounting is a
potential later backend. The first release will favor broadly available,
unprivileged data sources.

## Relationship to timeless-acct

`timeless-acct` is the currently working Linux accounting collector: kernel
exit accounting, cgroup/unit series, job trees, SQL access, and a terminal
viewer. Timeless Linux is a broader, planned redesign of a local-first system
flight recorder with journald ingestion, lifecycle events, and desktop/Canvas
integration. Its detailed collector boundary and distribution support contract
are defined in `COLLECTION.md` in the repository; the roadmap is in
`ROADMAP.md`.

## Links

- Repository: https://github.com/TimelessMetrics/timeless_linux
- `COLLECTION.md` — collector boundary and distribution support contract
- `ROADMAP.md` — initial roadmap
