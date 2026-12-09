#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

MONGO_URI="mongodb://localhost:27017/draw_module?replicaSet=rsElectoral"

die() { echo "ERROR: $*" >&2; exit 1; }

command -v docker >/dev/null 2>&1 || die "docker not found"
docker compose version >/dev/null 2>&1 || die "docker compose not found"
command -v python3 >/dev/null 2>&1 || die "python3 not found"

python3 - <<'PY' || die "missing python deps (pip install neo4j pymongo cassandra-driver)"
import importlib.util
missing = [m for m in ("neo4j", "pymongo", "cassandra") if importlib.util.find_spec(m) is None]
if missing:
    print("missing: " + ", ".join(missing))
    raise SystemExit(1)
PY

START=$SECONDS

echo "[1/3] Neo4j"
"$ROOT/neo4j/scripts/init-db.sh"

echo "[2/3] MongoDB"
docker compose -f "$ROOT/mongodb/docker-compose.yml" down -v --remove-orphans >/dev/null 2>&1 || true
(
  cd "$ROOT/mongodb"
  docker compose up -d
  ./scripts/init-cluster.sh
  docker exec -i mongo1 mongosh "$MONGO_URI" --quiet < dbcode/schema.js
  python3 draw/draw.py
)

echo "[3/3] Cassandra"
docker compose -f "$ROOT/cassandra/docker-compose.yml" down -v --remove-orphans >/dev/null 2>&1 || true
(
  cd "$ROOT/cassandra"
  ./scripts/init-cluster.sh
  python3 processes/simulate_results.py --reset
)

echo "done in $((SECONDS - START))s"

docker exec neo4j cypher-shell -d elections \
  "MATCH (n) RETURN count(n) AS nodes; MATCH ()-[r]->() RETURN count(r) AS relationships;"
docker exec mongo1 mongosh "$MONGO_URI" --quiet --eval \
  'db.getCollectionNames().sort().forEach(c => print(c + ": " + db.getCollection(c).countDocuments()));'
docker exec cass1 cqlsh -e 'SELECT COUNT(*) FROM electoral_system."STATION_HAS_RECORD_RECORD";'
