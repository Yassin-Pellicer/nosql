#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

RS="rsElectoral"

wait_node() {
  local port="$1"
  for _ in $(seq 1 60); do
    if docker exec mongo1 mongosh --port "$port" --quiet --eval 'db.adminCommand({ping:1}).ok' >/dev/null 2>&1; then
      return 0
    fi
    sleep 2
  done
  echo "ERROR: node on port $port did not respond" >&2
  return 1
}

for port in 27017 27018 27019 27020 27021 27022; do
  wait_node "$port"
done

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

for _ in $(seq 1 90); do
  P=$(docker exec mongo1 mongosh --port 27017 --quiet --eval 'try { db.hello().isWritablePrimary ? "ok" : "no" } catch(e) { "no" }' 2>/dev/null | tr -d '\r\n')
  [ "$P" = "ok" ] && break
  sleep 2
done

docker exec mongo1 mongosh --port 27017 --quiet --eval 'rs.status().members.map(m => ({ name: m.name, state: m.stateStr }))'
