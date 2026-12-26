#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -n "${TIMELESS_LIBSQL:-}" ]; then
  LIBSQL="$TIMELESS_LIBSQL"
elif [ -d "$HOME/Documents/elixir/timeless/timeless-sqlite" ]; then
  LIBSQL="$HOME/Documents/elixir/timeless/timeless-sqlite"
elif [ -n "${TIMELESS_LIBSQL_DIR:-}" ]; then
  LIBSQL="$TIMELESS_LIBSQL_DIR"
else
  LIBSQL="$HOME/Documents/elixir/timeless/timeless-libsql"
fi
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cd "$WORK"
cp "$LIBSQL/target/release/libtimeless_ext.so" ./libtimeless_ext.so
cp "$LIBSQL/tools/demogen/ext/target/release/libtimeless_demogen.so" ./libtimeless_demogen.so

printf '\033[1;32m$\033[0m sqlite3 -box demo.db\n'
sleep 0.4

python3 "$DIR/pty_drive.py" --delay 1.0 --startup 1.0 --cols 110 -- sqlite3 -box demo.db <<'EOF'
.prompt "sqlite> "
.load ./libtimeless_ext
.load ./libtimeless_demogen
PRAGMA auto_vacuum = INCREMENTAL;
PRAGMA journal_mode = WAL;
SELECT timeless_demo('seed','small');
SELECT key, value FROM timeless_stats('metrics')
 WHERE key IN ('series','disk_points','bytes_on_disk');
SELECT key, value FROM timeless_stats('logs')
 WHERE key LIKE 'compression_%' OR key IN ('total_entries','bytes_on_disk');
SELECT key, value FROM timeless_stats('spans')
 WHERE key LIKE 'compression_%' OR key IN ('total_spans','bytes_on_disk');
.quit
EOF
sleep 1.5
