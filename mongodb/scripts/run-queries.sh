#!/usr/bin/env bash
# ============================================================
# Ejecuta las consultas de ejemplo contra el replica set
# rsElectoral sin tener que copiar ficheros al contenedor.
#
# Uso:
#   ./scripts/run-queries.sh              # ejecuta dbcode/queries.js
#   ./scripts/run-queries.sh otro.js      # ejecuta otro fichero .js
#
# Requisitos:
#   - Clúster levantado (docker compose up -d && ./scripts/init-cluster.sh)
#   - Datos cargados (dbcode/schema.js + draw/draw.py)
# ============================================================
set -euo pipefail

cd "$(dirname "$0")/.."

QUERIES_FILE="${1:-dbcode/queries.js}"
CONTAINER="mongo1"
URI="mongodb://localhost:27017,localhost:27018,localhost:27019,localhost:27020,localhost:27021,localhost:27022/draw_module?replicaSet=rsElectoral"

if [ ! -f "$QUERIES_FILE" ]; then
  echo "ERROR: no existe el fichero '$QUERIES_FILE'." >&2
  exit 1
fi

if [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || echo false)" != "true" ]; then
  echo "ERROR: el contenedor '$CONTAINER' no está en ejecución." >&2
  echo "Levanta el clúster con: docker compose up -d && ./scripts/init-cluster.sh" >&2
  exit 1
fi

echo "== Ejecutando '$QUERIES_FILE' contra rsElectoral (draw_module)..."
echo ""

# --file /dev/stdin: imprescindible para que mongosh trate la entrada
# como un script y no como una REPL interactiva línea a línea.
if ! docker exec -i "$CONTAINER" mongosh "$URI" --quiet --file /dev/stdin < "$QUERIES_FILE"; then
  echo "" >&2
  echo "ERROR: falló la ejecución de las consultas." >&2
  echo "Comprueba que el clúster tiene un primario:" >&2
  echo "  docker exec mongo1 mongosh --port 27017 --quiet --eval 'rs.status().members.map(m => m.stateStr)'" >&2
  exit 1
fi

echo ""
echo "== Fin."
