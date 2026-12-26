---
title: timeless-acct (Linux)
description: System and process accounting history for Linux in timeless-sqlite — sar-style metrics, per-unit and per-process series, exit records, job spans, and a terminal viewer that rewinds.
section: Accounting
order: 10
repo: https://github.com/TimelessMetrics/timeless-acct
---

# timeless-acct

**System and process accounting history for Linux, in timeless-sqlite.**

`timeless-acct` records five things:

- what **sar** records: CPU, memory, swap, paging, disks, interfaces, TCP,
  pressure, filesystems;
- a set of series for every **unit**: each systemd service, each container,
  each desktop application, under a name that outlives a restart;
- a set of series for every **process** that lives long enough to have one;
- an **accounting record for every process that ends**, however briefly it
  lived, with what it was running;
- a **trace for every job**: each build, each pipeline, each run of a service,
  as the tree of processes it was.

It stores them in timeless-sqlite, so they can be put on a Timeless Canvas and
the timeline dragged back: what was this host doing, and which process was
doing it, at 03:12 last Tuesday. It also has a terminal viewer with the same
timeline.

{{cast:acct-linux-once}}

## Getting started

From a [release](https://github.com/TimelessMetrics/timeless-acct/releases) for
x86_64 or aarch64 Linux (glibc 2.35+):

```bash
tar xzf timeless-acct-*-linux.tar.gz
cd timeless-acct-*-linux
sudo dist/install.sh
```

Or from source:

```bash
cargo build --release
sudo dist/install.sh
```

Building needs Rust 1.88+, a C compiler (SQLite is built in), and fetches
timeless-sqlite at the commit pinned in `Cargo.toml`. Linux only.

`dist/install.sh` installs:

| Path | What |
|---|---|
| `/usr/local/bin/timeless-acct` | the binary |
| `/etc/sysusers.d/timeless-acct.conf` | `timeless-acct` user and group |
| `/usr/local/lib/systemd/system/timeless-acct.service` | the service |
| `/usr/local/share/man/man1/timeless-acct*.1` | manual pages |
| shell completions for bash/zsh/fish | completions |

It starts the service recording into `/var/lib/timeless-acct` and adds the
invoking `sudo` user to the `timeless-acct` group so they can read the store.
Log out and back in once, then:

```bash
timeless-acct watch
```

Service control:

```bash
sudo systemctl stop timeless-acct     # stop recording (flushes what it holds)
sudo systemctl start timeless-acct    # resume in the same store
sudo systemctl status timeless-acct
journalctl -u timeless-acct
sudo dist/install.sh --uninstall      # removes service/binary/sysusers, keeps store
```

The service runs sandboxed as the `timeless-acct` user with only the
capabilities it needs. Running as a user without privileges still works but
misses processes that start and end between samples and other users' I/O;
`timeless-acct check` reports what it can see.

### Without installing

```bash
target/release/timeless-acct run        # Ctrl-C stops it
target/release/timeless-acct watch      # in another terminal
```

A user-run collector stores under `~/.local/share/timeless-acct` (or
`$XDG_DATA_HOME`); root stores under `/var/lib/timeless-acct`. `--data-dir`
selects another store.

## Commands

### `check`

Reports what the host and this user let the collector see, and what to do about
what it cannot.

### `once`

Takes two readings and prints what would be stored. Useful for verifying
permissions and readings without running a collector:

```bash
timeless-acct once --wait 1
```

### `run`

Collect until stopped.

```bash
timeless-acct run --data-dir /var/lib/timeless-acct
```

Key options: `--host`, `--interval` (default 10s), `--process-interval`
(default 10s), `--min-age` (30s before a process gets its own series),
`--kernel-threads`, `--no-system`, `--no-processes`, `--no-exit-accounting`,
`--no-exec-events`, `--no-units`, `--no-traces`, `--trace-max-age` (1h),
`--per-cpu`, `--net-exclude`, `--sink embedded|http|stdout`, retention options.

- `--sink embedded` (default) writes a local store.
- `--sink http` sends to the Timeless planes (metrics 8428, logs 9428, traces
  10428) for viewing on a Canvas.
- `--sink stdout` prints instead of storing.

Store options: `--retention` (7d), `--rollups` (`5m@30d,1h@180d`),
`--log-retention` (30d), `--trace-retention` (30d), `--store-limit` (2G),
`--flush-interval` (60s), `--maintain-interval` (3600s).

### Reading a store without a screen

```bash
timeless-acct top --at -15m
timeless-acct top --at "2026-09-29 03:12" --sort rss -n 10
timeless-acct exits --since -1h
timeless-acct exits --since -1d --status SIGKILL
timeless-acct exits --since 09:00 --comm rustc
timeless-acct exits --since -1h --summary          # by command, like sa(8)
timeless-acct exits --since -1h --summary --by unit
timeless-acct trees --since -1h                    # jobs as process trees
timeless-acct trees --comm rustc --failed
timeless-acct trees --unit caddy.service --width 0
```

Time formats accepted: `now`, `-90s`, `-15m`, `-2h`, `-1d`, `14:30`,
`"2026-09-29 14:30"`, ISO 8601 with offset, or epoch seconds. These read what
has been flushed; a running collector holds up to `--flush-interval` of samples
in memory.

{{cast:acct-linux-record}}

### `watch`

Full-screen terminal viewer with a timeline across the top:

```bash
timeless-acct watch
timeless-acct watch --at "2026-09-29 03:12" --view jobs
timeless-acct watch --data-dir /srv/copies/web-1
timeless-acct watch --print 120x30             # draw one screen as text and exit
```

Four views of one moment: units, processes, jobs that ran in the quarter hour
before, and processes that ended in it. Under the units and processes is the
selected row's last ten minutes.

| Key | Action |
|---|---|
| `←` `→` | one sample back/forward |
| `,` `.` | a minute |
| `<` `>` | ten minutes |
| `[` `]` | an hour |
| `{` `}` | a day |
| `home` | first moment in the store |
| `l`, `end` | now |
| `t` | go to a typed moment (`-15m`, `14:30`, date-time) |
| `m` | go to the moment of the selected exit or job |
| `-` `+` | longer/shorter timeline (ten minutes to a week) |
| `tab`, `1`–`4` | switch view |
| `↑` `↓`, `j` `k` | select row |
| `enter` | open row details |
| `esc` | back / leave search / leave viewer |
| `s` | sort by cpu, memory, i/o, name |
| `a` | show slices too |
| `/` | only what matches |
| `?` | help |
| `q` | quit |

Timeline marks: `▲` under the moment viewed, `!` where a process ended by a
fault, `·` where one was killed. `/` searches the screen immediately for what
matches by name/status and continues in the store, answering keys while it
reads. Searching for a killed process and pressing `m` jumps to the host as it
was then.

"Now" is read from the kernel (no collector needed) and every other moment from
the store. Going back from now lands on the last flushed moment (up to a minute
ago). Slices are hidden from units unless `a` is pressed.

{{cast:acct-linux-watch}}

### `feed`

The same data as newline-delimited JSON, for another program to draw:

```bash
timeless-acct feed
timeless-acct feed --view units --rows 20
```

It writes one JSON object per reading and accepts JSON requests on stdin for
what to look at (`at`, `shift`, `step`, `tab`, `sort`, `filter`, `unit`,
`sums`, `rows`, `window`, `tree`, `seq`). One reading every `--refresh` seconds
while "now" is watched; past moments are sent once and again when the store
changes.

### `completions`, `manual`, `help`

```bash
timeless-acct completions bash > /etc/bash_completion.d/timeless-acct
timeless-acct manual ./man
timeless-acct help
```

## What is recorded

Every series carries `host`.

### System: `sys_*`

CPU (`sys_cpu_{user,nice,system,iowait,irq,softirq,steal,guest,idle,busy}_pct`
per CPU with label `cpu`), load (`sys_load{1,5,15}`, `sys_procs_running`,
`sys_procs_blocked`, `sys_tasks`), pressure (`sys_pressure_{cpu,memory,io}_{some,full}_{avg10,pct}`),
paging and swap, memory bytes and percentages, disk throughput/util/queue/await,
filesystem usage, network per interface, TCP/UDP socket counters, file handles
and inodes, temperature sensors, fans, CPU frequency, power domains
(RAPL), uptime.

### Processes: `proc_*`

For each process older than `--min-age` (30s), labeled by `proc`, `pid`,
`comm`, `user`, and `unit` when applicable: CPU share of one CPU, CPU seconds,
wait and I/O wait, private memory, RSS, vsize, swap, threads, fds, I/O bytes per
second, page faults, context switches.

### Units: `unit_*`

For each systemd service, scope, slice, and user manager, from kernel cgroup
accounts: CPU, memory, processes, tasks, I/O, and more, labeled `unit` and
`kind` (`service`, `scope`, `slice`, `manager`).

### Totals: `procgroup_*`, `procuser_*`

Grouped by command and by user.

### Accounting records

A record for every process that ends, including those that lived
milliseconds — from the kernel's exit accounting, not sampling. Includes the
command, arguments, cwd, user, unit, start/end times, elapsed, CPU, peak RSS,
exit status or signal. This is what makes `timeless-acct exits` and the exits
view complete even for processes no sampler saw.

### Traces

A span per process exited and a tree per job: a build, pipeline, or service
run, assembled from process parentage. The tree is visible in `trees` and in
the `jobs` view. By default a job spans processes that start within one hour
of the job's first process (`--trace-max-age`).

### Secrets

The store holds command lines of every process that ran on the host. Anyone
who can read it can read those. The service store is group-readable by the
`timeless-acct` group.

## SQL access

The local store is three SQLite/libSQL databases — `metrics.db`, `logs.db`,
`traces.db` — laid out like the Timeless planes. You can open them read-only
and attach all three:

```sql
.load libtimeless_ext
ATTACH 'file:/var/lib/timeless-acct/logs.db?mode=ro' AS logs;
ATTACH 'file:/var/lib/timeless-acct/traces.db?mode=ro' AS traces;

SELECT ts, value FROM metric_samples
 WHERE name = 'proc_rss_bytes' AND json_extract(labels, '$.comm') = 'postgres';

SELECT message FROM logs.logs WHERE service = 'postgres' AND status = 'SIGKILL';
```

Samples are epoch seconds, records microseconds, spans nanoseconds. Opening
read-only lets queries run beside a collector that owns the store.

## Cost

Measured on a 22-CPU workstation with ~530 processes, 74 units, and 13–30
exits/second:

- Collector CPU ~0.65% of one CPU; a sweep takes ~25 ms.
- Memory 60–115 MB resident with ~11,000 series, mostly the engine index.
- ~4,800 samples per tick (~470 KB uncompressed to planes).
- Accounting records store at 33–39 bytes each (20–30× smaller); spans at ~51
  bytes (16×); samples at 1.1–3.5 bytes (5–15× vs binary timestamp+value).
- A busy workstation day is ~200–300 MB with 180-day rollups; the store limit
  (default 2 GB) evicts oldest data beyond it.

## Container

`ghcr.io/awksedgreep/timeless-acct` is a host agent in a container, built per
version. It needs host namespaces and capabilities:

```bash
sudo podman run -d --name timeless-acct \
  --pid=host --network=host --cgroupns=host --uts=host \
  ghcr.io/awksedgreep/timeless-acct
```

See `docs/running.md`, `docs/reading.md`, `docs/watching.md`, `docs/feed.md`,
`docs/recorded.md`, and `docs/cost.md` in the repository for full details.
