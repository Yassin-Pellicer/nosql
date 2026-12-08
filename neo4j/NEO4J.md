# Neo4j via Docker — no password, database `elections`

Neo4j is running with **authentication disabled** (no password) and a single database named **`elections`**.

```
Container: neo4j
Image:     neo4j:5  (Neo4j 5.26.34, Community Edition)
Status:    Up
Ports:     7474 (HTTP/Browser), 7687 (Bolt)
Database:  elections  (default, online)
Data:      named volume neo4j_data
Auth:      disabled (NEO4J_AUTH=none)
```

## Ficheros

```
neo4j/
├── NEO4J.md            # este documento
├── docker-compose.yml  # instancia Neo4j 5
├── scripts/
│   ├── init-db.sh      # borra todo, arranca y aplica dbcode/setup.cypher
│   └── run-queries.sh  # ejecuta dbcode/queries.cypher
└── dbcode/
    ├── setup.cypher    # esquema + datos
    └── queries.cypher  # consultas de ejemplo
```

## Scripts

```bash
./scripts/init-db.sh        # borra contenedor + volumen (base de datos desde cero),
                            # arranca Neo4j y aplica dbcode/setup.cypher
./scripts/run-queries.sh    # ejecuta dbcode/queries.cypher
                            # (o ./scripts/run-queries.sh otro.cypher)
```

Recreate command (Community has one database; the name is fixed at first startup):

```bash
docker run -d --name neo4j \
  --restart unless-stopped \
  -p 7474:7474 -p 7687:7687 \
  -e NEO4J_AUTH=none \
  -e NEO4J_initial_dbms_default__database=elections \
  -v neo4j_data:/data \
  neo4j:5
```

## Access

- **Browser:** http://localhost:7474 — opens straight in, no login, already on `elections`.
- **Bolt:** `bolt://localhost:7687` with `auth=None`, `database="elections"`.
- **CLI:** `docker exec -it neo4j cypher-shell -d elections`

Verified working:
```
$ docker exec neo4j cypher-shell -d system "SHOW DATABASES YIELD name, currentStatus, default;"
"elections", "online", TRUE
"system",    "online", FALSE

$ docker exec neo4j cypher-shell "MATCH (n) RETURN count(n) AS nodes;"
nodes
0
```

## Connecting from code

```python
from neo4j import GraphDatabase
driver = GraphDatabase.driver("bolt://localhost:7687", auth=None)
driver.execute_query("MATCH (n) RETURN count(n)", database_="elections")
```

Add `-u neo4j` style credentials later only if you re-enable auth.

## Management

```bash
docker stop neo4j        # stop
docker start neo4j       # start again
docker logs -f neo4j     # logs
docker rm -f neo4j       # delete container (data volume stays)
docker volume rm neo4j_data   # delete data too
```

Things to know:
- The `--restart unless-stopped` flag means it auto-starts with Docker.
- Data persists in the `neo4j_data` volume, so removing/recreating the container won't lose your graph (but deleting the volume will)
- **Community Edition supports only one standard database.** `CREATE DATABASE` fails with `Unsupported administration command`; that is Enterprise-only.
- The database name is set by `initial.dbms.default_database` and **only applies on first initialization**. To change it later you must dump/load the data into a fresh volume, or use a separate container per database.
- The instance is defined in `docker-compose.yml`; `scripts/init-db.sh` recreates it from scratch.
- **No auth = anyone who can reach these ports has full admin access.** Keep it bound to localhost/firewalled and never expose it to the internet.
- Run command: `docker exec -i neo4j cypher-shell -d elections --fail-fast < dbcode/setup.cypher` 

To reset: 
```
./scripts/init-db.sh   # borra todo (contenedor + volumen) y recarga dbcode/setup.cypher
```