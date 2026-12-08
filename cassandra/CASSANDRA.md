# Cassandra — 6-node cluster (scrutiny)

Wide-column database that stores the **incremental scrutiny records**, the
aggregated results, the electoral minutes and the incidents.

> Architecture: **6-node cluster** `cass1..cass6` in Docker (dedicated bridge
> network), **RF = 6** with `NetworkTopologyStrategy`, a single datacenter.
> No authentication (lab environment).

---

## 1. Architecture

| Node | Role | CQL (host) | Container |
|------|------|-----------|-----------|
| `cass1` | seed | `localhost:9042` | `cass1` |
| `cass2` | seed | `localhost:9043` | `cass2` |
| `cass3` | data | `localhost:9044` | `cass3` |
| `cass4` | data | `localhost:9045` | `cass4` |
| `cass5` | data | `localhost:9046` | `cass5` |
| `cass6` | data | `localhost:9047` | `cass6` |

- Network: `cassandra_cassnet` (bridge). Seeds: `cass1,cass2`.
- `datacenter1` / `rack1`, `GossipingPropertyFileSnitch`.
- Keyspace `electoral_system`: `'datacenter1': 6` (every partition on all 6 nodes).
- `nodetool status` must show all **6 nodes `UN`** and `Owns 100.0%`.

> **Sequential startup required.** Cassandra 4.1 does not allow concurrent
> bootstraps (token collisions), so `init-cluster.sh` starts one node, waits
> until it is `UN`, and moves to the next.

---

## 2. Files

```
cassandra/
├── docker-compose.yml          # 6 nodes cass1..cass6 (bridge network)
├── CASSANDRA.md                # this document
├── scripts/
│   ├── init-cluster.sh         # sequential startup + applies dbcode/schema.cql
│   ├── run-queries.sh          # runs dbcode/queries.cql
│   └── audit-results.sh        # cross-checks the aggregate tables
├── dbcode/
│   ├── schema.cql              # keyspace + 9 tables
│   └── queries.cql             # 7 example queries
└── processes/
    ├── simulate_results.py     # simulates and loads the results
    ├── run_queries.py          # executes the .cql queries
    ├── audit_results.py        # audit of the aggregate totals
    └── parties.json            # parties (incl. BLANK/NULL) and base shares
```

---

## 3. Startup

```bash
cd cassandra
docker compose up -d          # (optional) only creates the network
./scripts/init-cluster.sh     # starts nodes one by one + dbcode/schema.cql
```

The script takes a few minutes (6 sequential bootstraps). It applies
`dbcode/schema.cql` at the end and prints the cluster status.

> Startup tuning (lab only): `docker-compose.yml` sets
> `-Dcassandra.ring_delay_ms=2000` and
> `-Dcassandra.skip_wait_for_gossip_to_settle=0` to remove the default
> 30 s ring delay and the 8 s gossip-settle rounds. The nodes are still
> started sequentially to avoid concurrent token allocation.

---

## 4. Results simulation

`processes/simulate_results.py` reads `processes/parties.json`, gets the territorial structure from
**Neo4j** (stations → section → municipality → province and eligible census)
and simulates the scrutiny of each station.

### 4.1 `parties.json`

```json
{
  "processId": "GE-2026-29N",
  "electionDate": "2026-11-29",
  "turnout": { "mean": 0.795, "std": 0.03 },
  "parties": [
    { "acronym": "PP",      "name": "Partido Popular",                  "type": "PARTY", "share": 0.33 },
    { "acronym": "PSOE",    "name": "Partido Socialista Obrero Español", "type": "PARTY", "share": 0.29 },
    { "acronym": "VOX",     "name": "Vox",                              "type": "PARTY", "share": 0.16 },
    { "acronym": "PODEMOS", "name": "Podemos",                          "type": "PARTY", "share": 0.05 },
    { "acronym": "FA",      "name": "Frente Amplio",                    "type": "PARTY", "share": 0.05 }
  ]
}
```

The `share` values are normalized to 1.0 and get lognormal noise per station
(`sigma = 0.30`), so the final percentage is pseudo-random.

### 4.2 Run

```bash
pip install cassandra-driver neo4j   # first time
python3 processes/simulate_results.py --reset           # truncates and reloads
python3 processes/simulate_results.py --limit 20        # test with 20 stations
```

Phases:
1. Inserts the 5 candidacies (deterministic UUID per `processId:acronym`).
2. Splits each section's census among its stations.
3. Per station: `totalVotes = census × turnout`, vote allocation with noise,
   **incremental records** every 100 votes (`votes` cumulative), final result,
   electoral minute and (2 % of stations) one incident.
4. Aggregates by municipality, province and candidacy.
5. Seed per `stationId` → reproducible results.

### 4.3 Generated data (example run)

| Table | Rows |
|-------|------|
| `candidacies` | 5 |
| `resultsByStation` | 9,784 |
| `resultsByMunicipality` | 2,486 |
| `resultsByProvince` | 260 |
| `resultsByCandidacy` | 9,784 |
| `records` | 16,528 |
| `electoralMinutes` | 1,989 |
| `incidents` | 39 |

Simulated national result: PP 36.6 %, PSOE 33.0 %, VOX 18.7 %,
PODEMOS 5.9 %, FA 5.8 % (232,314 votes cast).

---

## 5. Verification

```bash
# Cluster status: 6 UN nodes, Owns 100%
docker exec cass1 nodetool status

# Keyspace replication
docker exec cass1 cqlsh -e \
  "SELECT keyspace_name, replication FROM system_schema.keyspaces \
   WHERE keyspace_name='electoral_system';"

# Row counts
docker exec cass1 cqlsh -e \
  'SELECT COUNT(*) FROM electoral_system."resultsByStation";'
```

Consistency checks already validated:
- `resultsByStation`, `resultsByMunicipality`, `resultsByProvince` and
  `resultsByCandidacy` add up to the same total.
- The record with the highest `sequence` for each (station, candidacy) matches
  `resultsByStation`.
- Each station's `totalVotes` matches the sum of its candidacies' votes.
- `votes` in the records is monotonically increasing.
- Every station has its electoral minute.

---

## 6. Fault tolerance

With **RF = 6** and `QUORUM` (4), the cluster tolerates **2 failed nodes** for
reads and writes:

```bash
docker stop cass3 cass5
docker exec cass1 cqlsh -e 'CONSISTENCY QUORUM; SELECT COUNT(*) FROM electoral_system."candidacies";'
docker start cass3 cass5
```

| Failures | Status |
|----------|--------|
| 0–2 nodes | OK with QUORUM |
| 3 nodes | No quorum (reads with ONE only) |

---

## 7. Useful commands

```bash
docker compose ps
docker logs -f cass1
docker exec -it cass1 cqlsh
docker exec cass1 nodetool status
docker compose down        # stop (keeps data)
docker compose down -v     # stop AND delete data (destructive!)
```

---

## 8. Running the example queries

```bash
./scripts/run-queries.sh              # runs dbcode/queries.cql (7 queries)
./scripts/run-queries.sh otro.cql     # runs any other .cql file
```

`processes/run_queries.py` parses `dbcode/queries.cql`, executes each statement against
`electoral_system` and prints every result set with its title. It resolves
`candidacyId` UUIDs to party acronyms. It requires `cassandra-driver`
(`pip install cassandra-driver`).

For a raw cqlsh session:

```bash
docker exec -i cass1 cqlsh < dbcode/queries.cql
```

### Result audit

Q6 (`dbcode/queries.cql`) returns the total votes and number of stations per party
from `resultsByCandidacy`. To cross-check the four aggregate tables:

```bash
./scripts/audit-results.sh                 # process GE-2026-29N
./scripts/audit-results.sh OTRO-PROCESO    # any other processId
```

It verifies that, for every candidacy, the total is identical in
`resultsByStation`, `resultsByMunicipality`, `resultsByProvince` and
`resultsByCandidacy`, and prints `AUDITORIA OK` (exit code 0) or the mismatches
(exit code 1).

### Blank and null votes

The simulation includes the `BLANK` and `NULL` pseudo-candidacies from
`processes/parties.json`. During the load, `processes/simulate_results.py` also writes
`resultsByVoteType`, a per-process summary with the quantity of blank/null
votes, the total votes cast and the resulting percentage. Q7 reads it in a
single partition:
