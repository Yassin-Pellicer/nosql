#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

QUERIES_FILE="${1:-dbcode/queries.js}"
CONTAINER="mongo1"
URI="mongodb://localhost:27017,localhost:27018,localhost:27019,localhost:27020,localhost:27021,localhost:27022/draw_module?replicaSet=rsElectoral"

[ -f "$QUERIES_FILE" ] || { echo "ERROR: missing '$QUERIES_FILE'" >&2; exit 1; }

if [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || echo false)" != "true" ]; then
  echo "ERROR: container '$CONTAINER' is not running" >&2
  exit 1
fi

docker exec -i "$CONTAINER" mongosh "$URI" --quiet --file /dev/stdin < "$QUERIES_FILE"
