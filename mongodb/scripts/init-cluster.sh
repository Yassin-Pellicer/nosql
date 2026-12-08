#!/usr/bin/env bash
# Inicializa el replica set "rsElectoral" (sin autenticacion).
# Ejecutar DESPUES de levantar los contenedores (docker compose up -d).
# Usa mongosh dentro de los contenedores (no requiere mongosh en el host).
set -euo pipefail
cd "$(dirname "$0")/.."

RS="rsElectoral"

wait_node() {
  local port="$1"
  for i in $(seq 1 60); do
    if docker exec mongo1 mongosh --port "$port" --quiet --eval 'db.adminCommand({ping:1}).ok' >/dev/null 2>&1; then
      echo "  puerto $port listo."
      return 0
    fi
    sleep 2
  done
  echo "ERROR: el nodo del puerto $port no respondio." >&2
  return 1
}

echo "== 1/3 Esperando a los 6 nodos (localhost:27017..27022)..."
for port in 27017 27018 27019 27020 27021 27022; do
  wait_node "$port"
done

echo "== 2/3 Iniciando replica set ${RS}..."
docker exec -i mongo1 mongosh --port 27017 --quiet <<EOF
rs.initiate({
  _id: "${RS}",
  members: [
    { _id: 0, host: "localhost:27017", priority: 3 },
    { _id: 1, host: "localhost:27018", priority: 2 },
    { _id: 2, host: "localhost:27019", priority: 2 },
    { _id: 3, host: "localhost:27020", priority: 1 },
    { _id: 4, host: "localhost:27021", priority: 1 },
    { _id: 5, host: "localhost:27022", priority: 0, hidden: true, secondaryDelaySecs: 3600 }
  ]
})
EOF

echo "== 3/3 Esperando a que haya PRIMARIO..."
for i in $(seq 1 90); do
  P=$(docker exec mongo1 mongosh --port 27017 --quiet --eval 'try { db.hello().isWritablePrimary ? "ok" : "no" } catch(e) { "no" }' 2>/dev/null | tr -d '\r\n')
  if [ "$P" = "ok" ]; then
    echo "  Primario elegido."
    break
  fi
  if [ "$i" = 90 ]; then
    echo "ERROR: no se eligio primario en el tiempo esperado." >&2
    docker exec mongo1 mongosh --port 27017 --quiet --eval 'rs.status()' || true
    exit 1
  fi
  sleep 2
done

echo ""
echo "== Estado del replica set:"
docker exec mongo1 mongosh --port 27017 --quiet --eval 'rs.status().members.map(m => ({ name: m.name, state: m.stateStr }))'
echo ""
echo "Hecho. Ya puedes cargar el esquema (dbcode/schema.js) y ejecutar draw/draw.py."
