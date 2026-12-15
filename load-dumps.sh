#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

MONGO_URI="mongodb://localhost:27017/draw_module?replicaSet=rsElectoral"

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  echo "Usage: $0"
  echo "Replaces MongoDB and Cassandra contents with the bundled dumps."
  exit 0
fi

if [ $# -gt 0 ]; then
  echo "ERROR: unknown option '$1'" >&2
  exit 1
fi

die() { echo "ERROR: $*" >&2; exit 1; }

command -v docker >/dev/null 2>&1 || die "docker not found"
docker compose version >/dev/null 2>&1 || die "docker compose not found"

for container in mongo1 cass1; do
  if [ "$(docker inspect -f '{{.State.Running}}' "$container" 2>/dev/null || echo false)" != "true" ]; then
    die "container '$container' is not running (run ./start.sh first)"
  fi
done

mongo_dump="$ROOT/mongodb/dbcode/dump.js"
cassandra_dump="$ROOT/cassandra/dbcode/dump.cql"

[ -f "$mongo_dump" ] || die "missing MongoDB dump: $mongo_dump"
[ -f "$cassandra_dump" ] || die "missing Cassandra dump: $cassandra_dump"

echo "Loading dumps..."

echo "[1/2] MongoDB ($(basename "$mongo_dump"))"
docker exec -i mongo1 mongosh "$MONGO_URI" --quiet < "$mongo_dump"

echo "[2/2] Cassandra ($(basename "$cassandra_dump"))"
docker exec -i cass1 cqlsh < "$cassandra_dump"

echo "Done: contents replaced from dumps."
