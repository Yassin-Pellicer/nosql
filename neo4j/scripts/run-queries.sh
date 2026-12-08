#!/usr/bin/env bash
# ============================================================
# Ejecuta las consultas de ejemplo contra Neo4j (base de datos
# "elections") sin tener que copiar ficheros al contenedor.
#
# Uso:
#   ./scripts/run-queries.sh              # ejecuta dbcode/queries.cypher
#   ./scripts/run-queries.sh otro.cypher  # ejecuta otro fichero .cypher
#
# Requisitos:
#   - Neo4j arrancado y cargado: ./scripts/init-db.sh
# ============================================================
set -euo pipefail

cd "$(dirname "$0")/.."

QUERIES_FILE="${1:-dbcode/queries.cypher}"
CONTAINER="neo4j"
DATABASE="elections"

if [ ! -f "$QUERIES_FILE" ]; then
  echo "ERROR: no existe el fichero '$QUERIES_FILE'." >&2
  exit 1
fi

if [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || echo false)" != "true" ]; then
  echo "ERROR: el contenedor '$CONTAINER' no está en ejecución." >&2
  echo "Levántalo e inicializa la base de datos con: ./scripts/init-db.sh" >&2
  exit 1
fi

echo "== Ejecutando '$QUERIES_FILE' contra Neo4j ($DATABASE)..."
echo ""

if ! docker exec -i "$CONTAINER" cypher-shell -d "$DATABASE" --fail-fast < "$QUERIES_FILE"; then
  echo "" >&2
  echo "ERROR: falló la ejecución de las consultas." >&2
  exit 1
fi

echo ""
echo "== Fin."
