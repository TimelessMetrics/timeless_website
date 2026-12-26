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

printf '\033[1;32m$\033[0m sqlite3 -box telemetry.db\n'
sleep 0.4

python3 "$DIR/pty_drive.py" --delay 1.1 --cols 110 -- sqlite3 -box telemetry.db <<'EOF'
.prompt "sqlite> "
.load ./libtimeless_ext
CREATE VIRTUAL TABLE metrics USING timeless_metrics;
CREATE VIRTUAL TABLE logs USING timeless_logs(index_keys='service,host,status');
CREATE VIRTUAL TABLE traces USING timeless_traces;
INSERT INTO metrics(name,ts,value,labels) VALUES
  ('cpu_usage',1753000000,42.5,'{"host":"web1"}'),
  ('cpu_usage',1753000015,43.1,'{"host":"web1"}'),
  ('cpu_usage',1753000030,41.9,'{"host":"web2"}');
SELECT name, ts, value FROM metrics WHERE name = 'cpu_usage' ORDER BY ts;
INSERT INTO logs(ts,level,message,service,host,status) VALUES
  (1753000000123,'info','request completed','web','web1','200'),
  (1753000000456,'error','payment declined','payments','web1','402');
INSERT INTO logs(logs) VALUES ('flush');
SELECT ts, level, message FROM logs WHERE service = 'payments' AND level = 'error';
INSERT INTO traces(trace_id,span_id,name,service,kind,status,start_ts,duration_ns)
VALUES ('4bf92f3577b34da6a3ce929d0e0e4736','00f067aa0ba902b7','GET /checkout',
        'web','server','ok',1753000000123000000,8500000);
INSERT INTO traces(traces) VALUES ('flush');
SELECT hex(trace_id) AS trace, name, duration_ns FROM traces;
.quit
EOF
sleep 1.5
