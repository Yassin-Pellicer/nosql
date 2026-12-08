#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONTAINER="neo4j"
VOLUME="neo4j_data"
SETUP_FILE="dbcode/setup.cypher"

[ -f "$SETUP_FILE" ] || { echo "ERROR: missing '$SETUP_FILE'" >&2; exit 1; }

echo "Recreating Neo4j..."
docker compose down -v --remove-orphans >/dev/null 2>&1 || true
docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
docker volume rm -f "$VOLUME" >/dev/null 2>&1 || true
docker compose up -d

echo -n "Waiting for Neo4j"
for _ in $(seq 1 60); do
  if docker exec "$CONTAINER" cypher-shell -d elections "RETURN 1" >/dev/null 2>&1; then
    echo ""
    break
  fi
  echo -n "."
  sleep 2
done

if ! docker exec "$CONTAINER" cypher-shell -d elections "RETURN 1" >/dev/null 2>&1; then
  echo "ERROR: Neo4j did not become ready" >&2
  docker compose logs --tail=50 neo4j >&2 || true
  exit 1
fi

echo "Applying $SETUP_FILE"
docker exec -i "$CONTAINER" cypher-shell -d elections --fail-fast < "$SETUP_FILE"

docker exec "$CONTAINER" cypher-shell -d elections \
  "MATCH (n) RETURN count(n) AS nodes; MATCH ()-[r]->() RETURN count(r) AS relationships;"
