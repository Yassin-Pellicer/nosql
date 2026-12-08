#!/usr/bin/env bash
# ============================================================
# Inicializa Neo4j desde cero:
#   1. Elimina el contenedor y el volumen de datos anteriores
#      (la base de datos queda borrada por completo).
#   2. Arranca el nodo Neo4j con docker compose.
#   3. Espera a que esté listo y aplica setup.cypher.
#
# Uso:
#   ./scripts/init-db.sh
#
# Requisitos:
#   - Docker + docker compose
# ============================================================
set -euo pipefail

cd "$(dirname "$0")/.."

CONTAINER="neo4j"
VOLUME="neo4j_data"
SETUP_FILE="dbcode/setup.cypher"

if [ ! -f "$SETUP_FILE" ]; then
  echo "ERROR: no existe el fichero '$SETUP_FILE'." >&2
  exit 1
fi

# ------------------------------------------------------------
# 1. Borrado total de la base de datos
# ------------------------------------------------------------
echo "== Eliminando contenedor y volumen anteriores de Neo4j..."
docker compose down -v --remove-orphans >/dev/null 2>&1 || true
# Por si el contenedor/volumen se crearon con `docker run` (sin compose).
docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
docker volume rm -f "$VOLUME" >/dev/null 2>&1 || true

# ------------------------------------------------------------
# 2. Arranque del nodo
# ------------------------------------------------------------
echo "== Arrancando Neo4j..."
docker compose up -d

# ------------------------------------------------------------
# 3. Espera activa a que Bolt/Cypher estén disponibles
# ------------------------------------------------------------
echo -n "== Esperando a que Neo4j esté listo"
READY=0
for _ in $(seq 1 60); do
  if docker exec "$CONTAINER" cypher-shell -d elections "RETURN 1" >/dev/null 2>&1; then
    READY=1
    break
  fi
  echo -n "."
  sleep 2
done
echo ""

if [ "$READY" -ne 1 ]; then
  echo "ERROR: Neo4j no respondió a tiempo." >&2
  docker compose logs --tail=50 neo4j >&2 || true
  exit 1
fi

# ------------------------------------------------------------
# 4. Carga del esquema y los datos
# ------------------------------------------------------------
echo "== Aplicando '$SETUP_FILE'..."
docker exec -i "$CONTAINER" cypher-shell -d elections --fail-fast < "$SETUP_FILE"

echo ""
echo "== Estado final =="
docker exec "$CONTAINER" cypher-shell -d elections \
  "MATCH (n) RETURN count(n) AS nodes; MATCH ()-[r]->() RETURN count(r) AS relationships;"

echo ""
echo "== Neo4j listo (http://localhost:7474)."
