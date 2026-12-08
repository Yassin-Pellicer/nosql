#!/usr/bin/env bash
# ============================================================
# init-all.sh — Bring-up completo y end-to-end del sistema NoSQL
#
# Crea y arranca TODOS los contenedores desde cero y aplica,
# en este orden, el esquema y los procesos de cada motor:
#
#   1. Neo4j      -> esquema + dominio electoral (dbcode/setup.cypher)
#   2. MongoDB    -> replica set + esquema + sorteo (draw/draw.py)
#   3. Cassandra  -> clúster + esquema + simulación del escrutinio
#
# ¡ATENCIÓN! Es DESTRUCTIVO: elimina los volúmenes de datos de los
# tres motores y los recrea desde cero.
#
# Uso:
#   ./init-all.sh
#
# Requisitos:
#   - Docker + docker compose
#   - python3 con: pip install neo4j pymongo cassandra-driver
# ============================================================
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

MONGO_URI="mongodb://localhost:27017/draw_module?replicaSet=rsElectoral"

log() {
  printf '\n\033[1;34m============================================================\n'
  printf '  %s\n' "$*"
  printf '============================================================\033[0m\n'
}

die() {
  printf '\nERROR: %s\n' "$*" >&2
  exit 1
}

# ------------------------------------------------------------
# Comprobaciones previas
# ------------------------------------------------------------
command -v docker >/dev/null 2>&1 || die "no se encontró 'docker'."
docker compose version >/dev/null 2>&1 || die "no se encontró 'docker compose'."
command -v python3 >/dev/null 2>&1 || die "no se encontró 'python3'."

python3 - <<'PY' || die "faltan dependencias de Python (pip install neo4j pymongo cassandra-driver)."
import importlib.util
missing = [m for m in ("neo4j", "pymongo", "cassandra") if importlib.util.find_spec(m) is None]
if missing:
    print("Módulos de Python que faltan: " + ", ".join(missing))
    raise SystemExit(1)
PY

START=$SECONDS

# ------------------------------------------------------------
# 1. NEO4J (su init-db.sh ya borra contenedor + volumen)
# ------------------------------------------------------------
log "[1/3] Neo4j — base de datos desde cero + setup.cypher"
"$ROOT/neo4j/scripts/init-db.sh"

# ------------------------------------------------------------
# 2. MONGODB — replica set + esquema + sorteo
# ------------------------------------------------------------
log "[2/3] MongoDB — replica set + esquema + draw"

# Recrear desde cero para que el esquema y el sorteo sean reproducibles.
docker compose -f "$ROOT/mongodb/docker-compose.yml" down -v --remove-orphans >/dev/null 2>&1 || true

(
  cd "$ROOT/mongodb"
  echo "-- Levantando los 6 nodos mongo1..mongo6"
  docker compose up -d

  echo "-- Iniciando el replica set rsElectoral"
  ./scripts/init-cluster.sh

  echo "-- Aplicando dbcode/schema.js"
  docker exec -i mongo1 mongosh "$MONGO_URI" --quiet < dbcode/schema.js

  echo "-- Ejecutando el sorteo (draw/draw.py)"
  python3 draw/draw.py
)

# ------------------------------------------------------------
# 3. CASSANDRA — clúster + esquema + simulación del escrutinio
# ------------------------------------------------------------
log "[3/3] Cassandra — clúster + esquema + simulación"

# Recrear desde cero (el clúster se arranca secuencialmente en init-cluster.sh).
docker compose -f "$ROOT/cassandra/docker-compose.yml" down -v --remove-orphans >/dev/null 2>&1 || true

(
  cd "$ROOT/cassandra"
  echo "-- Arrancando los 6 nodos y aplicando dbcode/schema.cql"
  ./scripts/init-cluster.sh

  echo "-- Simulando y cargando resultados (processes/simulate_results.py)"
  python3 processes/simulate_results.py --reset
)

# ------------------------------------------------------------
# Resumen final
# ------------------------------------------------------------
log "Sistema listo en $((SECONDS - START)) s"

echo "-- Neo4j:"
docker exec neo4j cypher-shell -d elections \
  "MATCH (n) RETURN count(n) AS nodes; MATCH ()-[r]->() RETURN count(r) AS relationships;"

echo "-- MongoDB:"
docker exec mongo1 mongosh "$MONGO_URI" --quiet --eval '
  db.getCollectionNames().sort().forEach(c => print(c + ": " + db.getCollection(c).countDocuments()));
'

echo "-- Cassandra:"
docker exec cass1 cqlsh -e \
  'SELECT COUNT(*) FROM electoral_system."resultsByStation";'

echo ""
echo "== Todo listo: Neo4j -> MongoDB -> Cassandra."
