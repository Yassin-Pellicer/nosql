#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

QUERIES_FILE="${1:-dbcode/queries.cql}"
CONTAINER="cass1"

[ -f "$QUERIES_FILE" ] || { echo "ERROR: missing '$QUERIES_FILE'" >&2; exit 1; }

if [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || echo false)" != "true" ]; then
  echo "ERROR: container '$CONTAINER' is not running" >&2
  exit 1
fi

python3 processes/run_queries.py "$QUERIES_FILE"
