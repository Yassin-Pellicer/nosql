#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

start_and_wait() {
  local svc="$1" expected="$2"
  docker compose up -d "$svc"
  for _ in $(seq 1 90); do
    UP=$(docker exec cass1 nodetool status 2>/dev/null | grep -c '^UN' || true)
    [ "${UP:-0}" -ge "$expected" ] && return 0
    sleep 5
  done
  echo "ERROR: $svc did not reach $expected UN nodes" >&2
  docker exec cass1 nodetool status || true
  return 1
}

start_and_wait cass1 1
start_and_wait cass2 2
start_and_wait cass3 3
start_and_wait cass4 4
start_and_wait cass5 5
start_and_wait cass6 6

docker exec -i cass1 cqlsh < dbcode/schema.cql
docker exec cass1 nodetool status
