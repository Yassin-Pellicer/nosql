#!/usr/bin/env bash
# Levanta el clúster de 6 nodos Cassandra de forma SECUENCIAL y aplica el
# esquema. Cassandra no admite bootstraps concurrentes con la configuración
# por defecto (colisiones de tokens), así que arrancamos un nodo cada vez y
# esperamos a que esté UN antes de arrancar el siguiente.
#
# Uso: ./scripts/init-cluster.sh
set -euo pipefail
cd "$(dirname "$0")/.."

start_and_wait() {
  local svc="$1"
  local expected="$2"
  echo "-- arrancando ${svc} (esperando ${expected} nodos UN)"
  docker compose up -d "${svc}"
  for i in $(seq 1 90); do
    UP=$(docker exec cass1 nodetool status 2>/dev/null | grep -c '^UN' || true)
    if [ "${UP:-0}" -ge "${expected}" ]; then
      echo "   ${svc} listo (${UP} nodos UN)"
      return 0
    fi
    sleep 5
  done
  echo "ERROR: ${svc} no alcanzó ${expected} nodos UN." >&2
  docker exec cass1 nodetool status || true
  return 1
}

start_and_wait cass1 1
start_and_wait cass2 2
start_and_wait cass3 3
start_and_wait cass4 4
start_and_wait cass5 5
start_and_wait cass6 6

echo ""
echo "== Aplicando dbcode/schema.cql =="
docker exec -i cass1 cqlsh < dbcode/schema.cql

echo ""
echo "== Estado del cluster =="
docker exec cass1 nodetool status
