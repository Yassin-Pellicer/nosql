#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

if [ "${1:-}" != "-y" ] && [ "${1:-}" != "--yes" ]; then
  read -r -p "Remove all Neo4j/MongoDB/Cassandra containers, volumes and networks? [y/N] " answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) echo "Cancelled."; exit 0 ;;
  esac
fi

for compose in neo4j mongodb cassandra; do
  docker compose -f "$ROOT/$compose/docker-compose.yml" down -v --remove-orphans 2>/dev/null || true
done

for container in neo4j mongo1 mongo2 mongo3 mongo4 mongo5 mongo6 \
                 cass1 cass2 cass3 cass4 cass5 cass6; do
  docker rm -f "$container" >/dev/null 2>&1 || true
done

for volume in neo4j_data \
              mongodb_mongo1_data mongodb_mongo2_data mongodb_mongo3_data \
              mongodb_mongo4_data mongodb_mongo5_data mongodb_mongo6_data \
              cassandra_cass1_data cassandra_cass2_data cassandra_cass3_data \
              cassandra_cass4_data cassandra_cass5_data cassandra_cass6_data \
              mongo1_data mongo2_data mongo3_data mongo4_data mongo5_data mongo6_data \
              cass1_data cass2_data cass3_data cass4_data cass5_data cass6_data; do
  docker volume rm -f "$volume" >/dev/null 2>&1 || true
done

for network in neo4j_default cassandra_cassnet mongodb_default; do
  docker network rm "$network" >/dev/null 2>&1 || true
done

find "$ROOT" -type d -name __pycache__ -prune -exec rm -rf {} + 2>/dev/null || true

echo "Removed. Recreate with ./init-all.sh"
