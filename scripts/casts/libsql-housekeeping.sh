#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -n "${TIMELESS_SQLITE_DIR:-}" ]; then
  SQLITE_DIR="$TIMELESS_SQLITE_DIR"
elif [ -d "$HOME/Documents/elixir/timeless/timeless-sqlite" ]; then
  SQLITE_DIR="$HOME/Documents/elixir/timeless/timeless-sqlite"
elif [ -n "${TIMELESS_LIBSQL_DIR:-}" ]; then
  SQLITE_DIR="$TIMELESS_LIBSQL_DIR"
else
  SQLITE_DIR="$HOME/Documents/elixir/timeless/timeless-libsql"
fi
EXT="$SQLITE_DIR/target/release/libtimeless_ext.so"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cd "$WORK"
cp "$EXT" ./libtimeless_ext.so

printf '\033[1;32m$\033[0m sqlite3 -box housekeeping.db\n'
sleep 0.4

python3 "$DIR/pty_drive.py" --delay 1.0 --cols 110 -- sqlite3 -box housekeeping.db <<'EOF'
.prompt "sqlite> "
.load ./libtimeless_ext
PRAGMA auto_vacuum = INCREMENTAL;
PRAGMA journal_mode = WAL;
CREATE VIRTUAL TABLE metrics USING timeless_metrics;
CREATE VIRTUAL TABLE logs USING timeless_logs(index_keys='service');
INSERT INTO logs(ts, level, message, service) VALUES (1753000000123, 'info', 'request completed', 'web');
INSERT INTO logs(ts, level, message, service) VALUES (1753000000456, 'error', 'timeout calling upstream', 'web');
INSERT INTO logs(logs) VALUES ('flush');
INSERT INTO logs(logs) VALUES ('optimize');
SELECT count(*) AS entries FROM logs;
INSERT INTO logs(logs) VALUES ('prune:' || unixepoch());
SELECT count(*) AS entries_after_prune FROM logs;
INSERT INTO metrics(metrics) VALUES ('compact');
INSERT INTO metrics(metrics) VALUES ('prune:' || (unixepoch() - 30*86400));
SELECT 'metrics maintenance complete' AS status;
.quit
EOF
sleep 1.5
