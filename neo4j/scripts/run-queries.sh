#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

QUERIES_FILE="${1:-dbcode/queries.cypher}"
CONTAINER="neo4j"
DATABASE="elections"

[ -f "$QUERIES_FILE" ] || { echo "ERROR: missing '$QUERIES_FILE'" >&2; exit 1; }

if [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || echo false)" != "true" ]; then
  echo "ERROR: container '$CONTAINER' is not running (run ./scripts/init-db.sh)" >&2
  exit 1
fi

docker exec -i "$CONTAINER" cypher-shell -d "$DATABASE" --fail-fast < "$QUERIES_FILE"
