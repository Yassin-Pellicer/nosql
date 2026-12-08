#!/usr/bin/env bash
# ============================================================
# delete-all.sh — Elimina TODO el despliegue NoSQL
#
# Para y elimina los contenedores, volúmenes de datos y redes de
# Neo4j, MongoDB y Cassandra (los tres motores del proyecto).
#
# No toca otros contenedores/imágenes de Docker ajenos al proyecto.
#
# Uso:
#   ./delete-all.sh          # pide confirmación
#   ./delete-all.sh --yes    # sin confirmación
#   ./delete-all.sh -y       # sin confirmación
#
# ¡ATENCIÓN! Es DESTRUCTIVO: los datos de los tres motores se pierden.
# ============================================================
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

if [ "${1:-}" != "-y" ] && [ "${1:-}" != "--yes" ]; then
  echo "AVISO: se eliminarán TODOS los contenedores, volúmenes y redes de"
  echo "       Neo4j, MongoDB y Cassandra. Los datos se perderán."
  read -r -p "¿Continuar? [y/N] " answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) echo "Cancelado."; exit 0 ;;
  esac
fi

echo "== Parando y eliminando stacks de docker compose..."

# -v elimina también los volúmenes declarados; --remove-orphans limpia
# contenedores sobrantes del mismo proyecto.
docker compose -f "$ROOT/neo4j/docker-compose.yml" down -v --remove-orphans 2>/dev/null || true
docker compose -f "$ROOT/mongodb/docker-compose.yml" down -v --remove-orphans 2>/dev/null || true
docker compose -f "$ROOT/cassandra/docker-compose.yml" down -v --remove-orphans 2>/dev/null || true

echo "== Eliminando contenedores creados fuera de compose (docker run)..."

for container in neo4j \
                 mongo1 mongo2 mongo3 mongo4 mongo5 mongo6 \
                 cass1 cass2 cass3 cass4 cass5 cass6; do
  if docker container inspect "$container" >/dev/null 2>&1; then
    docker rm -f "$container" >/dev/null
    echo "   eliminado contenedor: $container"
  fi
done

echo "== Eliminando volúmenes de datos..."

for volume in neo4j_data \
              mongodb_mongo1_data mongodb_mongo2_data mongodb_mongo3_data \
              mongodb_mongo4_data mongodb_mongo5_data mongodb_mongo6_data \
              cassandra_cass1_data cassandra_cass2_data cassandra_cass3_data \
              cassandra_cass4_data cassandra_cass5_data cassandra_cass6_data \
              mongo1_data mongo2_data mongo3_data \
              mongo4_data mongo5_data mongo6_data \
              cass1_data cass2_data cass3_data \
              cass4_data cass5_data cass6_data; do
  if docker volume inspect "$volume" >/dev/null 2>&1; then
    docker volume rm -f "$volume" >/dev/null
    echo "   eliminado volumen: $volume"
  fi
done

echo "== Eliminando redes..."

for network in neo4j_default cassandra_cassnet mongodb_default; do
  if docker network inspect "$network" >/dev/null 2>&1; then
    docker network rm "$network" >/dev/null 2>&1 || true
    echo "   eliminada red: $network"
  fi
done

echo "== Limpiando cachés de Python del proyecto..."
find "$ROOT" -type d -name __pycache__ -prune -exec rm -rf {} + 2>/dev/null || true

echo ""
echo "== Listo. Todo el despliegue NoSQL ha sido eliminado."
echo "   Para volver a crearlo desde cero: ./init-all.sh"
