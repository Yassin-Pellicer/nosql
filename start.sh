#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

for compose in neo4j mongodb cassandra; do
  echo "Starting $compose..."
  docker compose -f "$ROOT/$compose/docker-compose.yml" start
done

echo "All instances started."
