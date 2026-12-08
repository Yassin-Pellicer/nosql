#!/usr/bin/env bash
# ============================================================
# Ejecuta las consultas de ejemplo contra el clúster Cassandra
# (keyspace electoral_system) y muestra cada resultado.
#
# Uso:
#   ./run-queries.sh              # ejecuta queries.cql
#   ./run-queries.sh otro.cql     # ejecuta otro fichero .cql
#
# Requisitos:
#   - Clúster levantado: docker compose up -d && ./init-cluster.sh
#   - Datos cargados:    python3 simulate_results.py --reset
#   - cassandra-driver:  pip install cassandra-driver
# ============================================================
set -euo pipefail

cd "$(dirname "$0")"

QUERIES_FILE="${1:-queries.cql}"
CONTAINER="cass1"

if [ ! -f "$QUERIES_FILE" ]; then
  echo "ERROR: no existe el fichero '$QUERIES_FILE'." >&2
  exit 1
fi

if [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || echo false)" != "true" ]; then
  echo "ERROR: el contenedor '$CONTAINER' no está en ejecución." >&2
  echo "Levanta el clúster con: docker compose up -d && ./init-cluster.sh" >&2
  exit 1
fi

python3 run_queries.py "$QUERIES_FILE"
