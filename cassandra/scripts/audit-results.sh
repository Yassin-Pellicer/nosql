#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONTAINER="cass1"

if [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || echo false)" != "true" ]; then
  echo "ERROR: container '$CONTAINER' is not running" >&2
  exit 1
fi

python3 processes/audit_results.py "${1:-GE-2026-29N}"
