#!/usr/bin/env bash
# ============================================================
# Audita los resultados de todos los partidos cruzando las cuatro
# tablas de agregados de Cassandra (resultsByStation, ...).
#
# Uso:
#   ./scripts/audit-results.sh                 # proceso GE-2026-29N
#   ./scripts/audit-results.sh OTRO-PROCESO    # otro processId
#
# Requisitos:
#   - Clúster levantado y datos cargados
#   - cassandra-driver: pip install cassandra-driver
# ============================================================
set -euo pipefail

cd "$(dirname "$0")/.."

CONTAINER="cass1"

if [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || echo false)" != "true" ]; then
  echo "ERROR: el contenedor '$CONTAINER' no está en ejecución." >&2
  echo "Levanta el clúster con: docker compose up -d && ./scripts/init-cluster.sh" >&2
  exit 1
fi

python3 processes/audit_results.py "${1:-GE-2026-29N}"
