#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/_common.sh"
IMAGE="ghcr.io/awksedgreep/timeless-stack:0.8.0"

p "podman image inspect $IMAGE --format '{{.Architecture}}  {{.Size}} bytes'"
podman image inspect "$IMAGE" --format '{{.Architecture}}  {{.Size}} bytes'
sleep 0.35

p "podman image inspect $IMAGE --format '{{index .Labels \"org.opencontainers.image.version\"}}  base={{index .Labels \"org.opencontainers.image.base.name\"}}'"
podman image inspect "$IMAGE" --format '{{index .Labels "org.opencontainers.image.version"}}  base={{index .Labels "org.opencontainers.image.base.name"}}'
sleep 0.35

p "podman image inspect $IMAGE --format '{{json .Config.ExposedPorts}}'"
podman image inspect "$IMAGE" --format '{{json .Config.ExposedPorts}}'
sleep 0.35

p "podman image inspect $IMAGE --format '{{json .Config.Entrypoint}} {{json .Config.Cmd}}'"
podman image inspect "$IMAGE" --format '{{json .Config.Entrypoint}} {{json .Config.Cmd}}'
sleep 0.5

p "# service map and health probe (when the container is running)"
cat <<'MAP'
  5556   TimelessUI             GET http://localhost:5556/
  8428   TimelessMetrics HTTP   GET http://localhost:8428/health
  9428   TimelessLogs HTTP      GET http://localhost:9428/health
  10428  TimelessTraces HTTP    GET http://localhost:10428/health
MAP
sleep 0.8

p "podman run -d --name timeless-stack -e SECRET_KEY_BASE=\"\$(openssl rand -base64 64)\" \\
  -p 5556:5556 -p 8428:8428 -p 9428:9428 -p 10428:10428 -v timeless_data:/data \\
  $IMAGE"
printf '  mounted data: /data  (metrics, logs, traces, UI database)\n'
sleep 1.5
