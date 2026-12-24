# Shared helpers for cast shell scripts. Source, don't execute.
CAST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$CAST_DIR/../.." && pwd)"
P_COUNT=0

# Print a shell prompt for the next command, pausing so the previous output
# can be read before the next step begins.
p() {
  if [ "$P_COUNT" -gt 0 ]; then
    sleep "${CAST_PAUSE:-1.3}"
  fi
  P_COUNT=$((P_COUNT + 1))
  printf '\n\033[1;32m$\033[0m %s\n' "$*"
}

wait_url() {
  local url="$1"
  for _ in $(seq 1 80); do
    curl -fsS "$url" >/dev/null 2>&1 && return 0
    sleep 0.25
  done
  printf 'server did not become ready: %s\n' "$url" >&2
  return 1
}
