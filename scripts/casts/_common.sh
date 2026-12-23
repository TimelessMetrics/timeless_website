# Shared helpers for cast shell scripts. Source, don't execute.
CAST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$CAST_DIR/../.." && pwd)"
p() { printf '\n\033[1;32m$\033[0m %s\n' "$*"; }
wait_url() {
  local url="$1"
  for _ in $(seq 1 80); do
    curl -fsS "$url" >/dev/null 2>&1 && return 0
    sleep 0.25
  done
  printf 'server did not become ready: %s\n' "$url" >&2
  return 1
}
