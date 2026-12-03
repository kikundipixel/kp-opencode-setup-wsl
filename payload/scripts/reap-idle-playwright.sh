#!/usr/bin/env bash
# Reap playwright-mcp browser processes leaked by finished subagent sessions.
# A browser is considered leaked when it is older than MIN_AGE_SEC and uses
# less than MAX_CPU_PCT CPU. Both are overridable by environment variable.
set -euo pipefail

MIN_AGE_SEC="${MIN_AGE_SEC:-1200}"
MAX_CPU_PCT="${MAX_CPU_PCT:-1.0}"

kill_tree() {
  local parent="$1"
  local child
  for child in $(pgrep -P "$parent" 2>/dev/null || true); do
    kill_tree "$child"
  done
  kill "$parent" 2>/dev/null || true
}

killed=0
while read -r pid etimes pcpu; do
  [ -z "${pid:-}" ] && continue
  awk -v a="$etimes" -v min="$MIN_AGE_SEC" 'BEGIN { exit !(a >= min) }' || continue
  awk -v c="$pcpu" -v max="$MAX_CPU_PCT" 'BEGIN { exit !(c < max) }' || continue
  kill_tree "$pid"
  killed=$((killed + 1))
  echo "reaped playwright-mcp pid $pid (age ${etimes}s, cpu ${pcpu}%)"
done < <(ps -eo pid=,etimes=,pcpu=,args= | awk '$0 ~ /[p]laywright-mcp/ {print $1, $2, $3}')

echo "reaped $killed idle playwright-mcp process(es)"
