#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/_common.sh"

p "timeless-acct check"
timeless-acct check
sleep 2.2

p "timeless-acct once --wait 1 | grep -E 'sys_(load1|cpu_.*_pct|mem_used_pct|pressure_cpu_some|fs_used_pct)' | head -18"
timeless-acct once --wait 1 \
  | grep -E '^(sys_load1|sys_cpu_(user|system|busy)_pct\{.*cpu="all"|sys_mem_used_pct|sys_pressure_cpu_some_avg10|sys_fs_used_pct\{.*mount="/")' \
  | head -18
sleep 3.5
