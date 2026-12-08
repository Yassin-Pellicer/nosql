"""
=====================================================================
 simulate_results.py — Simulación del escrutinio para Cassandra
=====================================================================
Lee `parties.json`, obtiene de Neo4j la estructura territorial (mesas,
secciones, municipios, provincias y censo elegible) y simula los
resultados de las elecciones:

  - reparte los votos por mesa con porcentajes pseudoaleatorios
    (participación ~ N(mean, std) y ruido por partido),
  - emite records incrementales cada 100 votos (votes acumulado),
  - materializa los resultados por mesa, municipio, provincia y
    candidatura,
  - resume los votos en blanco y nulos con su porcentaje,
  - genera un acta por mesa y algunas incidencias.

El reparto es determinista por mesa (semilla = stationId), por lo que
reejecutar el script reproduce exactamente los mismos resultados.

Dependencias:
  pip install cassandra-driver neo4j

Uso:
  python3 processes/simulate_results.py                 # todas las mesas
  python3 processes/simulate_results.py --reset         # vacía y recarga
  python3 processes/simulate_results.py --limit 20      # solo 20 mesas (prueba)
=====================================================================
"""

import argparse
import hashlib
import json
import math
import random
import uuid
from collections import Counter, defaultdict
from datetime import datetime, timedelta, timezone
from pathlib import Path

from cassandra.cluster import Cluster # type: ignore
from cassandra.concurrent import execute_concurrent # type: ignore
from neo4j import GraphDatabase

BASE_DIR = Path(__file__).resolve().parent
PARTIES_FILE = BASE_DIR / "parties.json"

NEO4J_URI = "bolt://localhost:7687"
NEO4J_DB = "elections"

CASSANDRA_CONTACT_POINTS = ["127.0.0.1"]
CASSANDRA_PORT = 9042
KEYSPACE = "electoral_system"

SEED = 20261129
NOISE_SIGMA = 0.30  # ruido lognormal por partido y mesa

TABLES = [
    "candidacies",
    "resultsByStation",
    "resultsByMunicipality",
    "resultsByProvince",
    "resultsByCandidacy",
    "resultsByVoteType",
    "records",
    "electoralMinutes",
    "incidents",
]

INCIDENT_REASONS = [
    "Delay in opening the polling station",
    "Census discrepancy",
    "Impugned ballot",
    "Counting device failure",
    "Replacement of a member during the scrutiny",
]


# ---------------------------------------------------------------------
# Entrada
# ---------------------------------------------------------------------
def load_config(path):
    with open(path, encoding="utf-8") as f:
        cfg = json.load(f)

    process_id = cfg["processId"]
    election_date = datetime.fromisoformat(cfg["electionDate"] + "T20:00:00+00:00")
    turnout = cfg.get("turnout", {"mean": 0.75, "std": 0.03})
    parties = cfg["parties"]

    # Normaliza los shares para que sumen 1.
    total_share = sum(p["share"] for p in parties)
    for p in parties:
        p["share"] = p["share"] / total_share

    return process_id, election_date, turnout, parties


def get_stations(neo):
    query = (
        "MATCH (s:ElectoralSection)-[:CONTAINS]->(ps:PollingStation) "
        "MATCH (m:Municipality)-[:CONTAINS]->(s) "
        "MATCH (m)-[:BELONGS_TO]->(pr:Province) "
        "OPTIONAL MATCH (s)<-[:REGISTERED_IN]-(p:Person) "
        "WHERE p.age >= 18 "
        "WITH ps, s, m, pr, count(p) AS eligible "
        "RETURN ps.stationId AS stationId, s.sectionId AS sectionId, "
        "m.municipalityId AS municipalityId, pr.provinceId AS provinceId, "
        "eligible "
        "ORDER BY ps.stationId"
    )
    with neo.session(database=NEO4J_DB) as session:
        return [dict(r) for r in session.run(query)]


# ---------------------------------------------------------------------
# Simulación
# ---------------------------------------------------------------------
def allocate_votes(total, weights):
    """Reparte `total` votos enteros según `weights` (método del resto mayor)."""
    raw = [total * w for w in weights]
    floors = [int(math.floor(x)) for x in raw]
    remainder = total - sum(floors)
    order = sorted(range(len(raw)), key=lambda i: raw[i] - floors[i], reverse=True)
    for i in order[:remainder]:
        floors[i] += 1
    return floors


def simulate_station(station, parties, cfg, census):
    """Devuelve (counts, records, scrutiny_date, total_votes)."""
    rng = random.Random(f"{SEED}:{station['stationId']}")

    turnout = min(0.95, max(0.45, rng.gauss(cfg["mean"], cfg["std"])))
    total_votes = int(round(census * turnout))
    if total_votes <= 0:
        return None

    # Ruido lognormal por partido + normalización.
    weights = [max(p["share"], 1e-9) * math.exp(rng.gauss(0, NOISE_SIGMA)) for p in parties]
    s = sum(weights)
    weights = [w / s for w in weights]

    counts = allocate_votes(total_votes, weights)

    # Orden de recuento de las papeletas (barajado determinista).
    ballots = []
    for idx, c in enumerate(counts):
        ballots.extend([idx] * c)
    rng.shuffle(ballots)

    start = station["_start"]
    cumulative = [0] * len(parties)
    records = []
    batch = 0
    for offset in range(0, len(ballots), 100):
        batch += 1
        chunk = ballots[offset : offset + 100]
        when = min(
            start + timedelta(minutes=2 * batch),
            station["_end"],
        )
        for idx, bc in Counter(chunk).items():
            cumulative[idx] += bc
            records.append(
                {
                    "station": station,
                    "candidacy": parties[idx],
                    "sequence": batch,
                    "scrutiny_date": when,
                    "total_votes": total_votes,
                    "votes": cumulative[idx],
                }
            )

    return counts, records, start, total_votes


# ---------------------------------------------------------------------
# Persistencia
# ---------------------------------------------------------------------
def truncate_all(session):
    for table in TABLES:
        session.execute(f'TRUNCATE {KEYSPACE}."{table}"')


def prepare_statements(session):
    return {
        "candidacy": session.prepare(
            f'INSERT INTO {KEYSPACE}."candidacies" '
            '("processId", "candidacyId", "name", "acronym", "type") '
            "VALUES (?, ?, ?, ?, ?)"
        ),
        "stationResult": session.prepare(
            f'INSERT INTO {KEYSPACE}."resultsByStation" '
            '("processId", "provinceId", "municipalityId", "stationId", '
            '"candidacyId", "votes", "scrutinyDate") VALUES (?, ?, ?, ?, ?, ?, ?)'
        ),
        "municipalityResult": session.prepare(
            f'INSERT INTO {KEYSPACE}."resultsByMunicipality" '
            '("processId", "provinceId", "municipalityId", "candidacyId", "votes") '
            "VALUES (?, ?, ?, ?, ?)"
        ),
        "provinceResult": session.prepare(
            f'INSERT INTO {KEYSPACE}."resultsByProvince" '
            '("processId", "provinceId", "candidacyId", "votes") '
            "VALUES (?, ?, ?, ?)"
        ),
        "candidacyResult": session.prepare(
            f'INSERT INTO {KEYSPACE}."resultsByCandidacy" '
            '("processId", "candidacyId", "provinceId", "municipalityId", '
            '"stationId", "votes") VALUES (?, ?, ?, ?, ?, ?)'
        ),
        "voteTypeResult": session.prepare(
            f'INSERT INTO {KEYSPACE}."resultsByVoteType" '
            '("processId", "type", "votes", "totalVotes", "percentage") '
            "VALUES (?, ?, ?, ?, ?)"
        ),
        "record": session.prepare(
            f'INSERT INTO {KEYSPACE}."records" '
            '("processId", "provinceId", "municipalityId", "stationId", '
            '"candidacyId", "recordId", "sequence", "scrutinyDate", '
            '"totalVotes", "votes") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'
        ),
        "minutes": session.prepare(
            f'INSERT INTO {KEYSPACE}."electoralMinutes" '
            '("processId", "provinceId", "municipalityId", "stationId", '
            '"minuteId", "scrutinyDate", "receptionDate", "status", '
            '"documentHash", "version") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'
        ),
        "incident": session.prepare(
            f'INSERT INTO {KEYSPACE}."incidents" '
            '("processId", "provinceId", "municipalityId", "stationId", '
            '"incidentId", "description", "date", "status") '
            "VALUES (?, ?, ?, ?, ?, ?, ?, ?)"
        ),
    }


def flush(session, stmt, rows, concurrency=64):
    if not rows:
        return
    execute_concurrent(
        session,
        [(stmt, params) for params in rows],
        concurrency=concurrency,
        raise_on_first_error=True,
    )


# ---------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------
def main():
    parser = argparse.ArgumentParser(description="Simula y carga el escrutinio en Cassandra")
    parser.add_argument("--reset", action="store_true", help="vacía las tablas antes de cargar")
    parser.add_argument("--limit", type=int, default=0, help="procesa solo N mesas (prueba)")
    parser.add_argument("--config", default=str(PARTIES_FILE), help="ruta del JSON de partidos")
    args = parser.parse_args()

    process_id, election_date, turnout, parties = load_config(args.config)
    candidacy_ids = {
        p["acronym"]: uuid.uuid5(uuid.NAMESPACE_URL, f"{process_id}:{p['acronym']}")
        for p in parties
    }

    print(f"[0] Proceso {process_id}: {len(parties)} candidaturas")
    for p in parties:
        print(f"    {p['acronym']:<8} {p['share']*100:6.2f}%  {p['name']}")

    print("[1] Leyendo la estructura territorial de Neo4j...")
    neo = GraphDatabase.driver(NEO4J_URI, auth=None)
    stations = get_stations(neo)
    neo.close()
    print(f"    {len(stations)} mesas")

    if args.limit:
        stations = stations[: args.limit]
        print(f"    limitado a {len(stations)} mesas")

    # Censo por mesa: reparte los elegibles de la sección entre sus mesas.
    by_section = defaultdict(list)
    for st in stations:
        by_section[st["sectionId"]].append(st)
    for section_stations in by_section.values():
        section_stations.sort(key=lambda s: s["stationId"])
        eligible = section_stations[0]["eligible"]
        n = len(section_stations)
        for idx, st in enumerate(section_stations):
            st["census"] = eligible // n + (1 if idx < eligible % n else 0)

    cluster = Cluster(CASSANDRA_CONTACT_POINTS, port=CASSANDRA_PORT)
    session = cluster.connect(KEYSPACE)

    if args.reset:
        print("[2] Vaciando tablas...")
        truncate_all(session)

    stmts = prepare_statements(session)

    # Candidacies
    cand_rows = [
        (process_id, candidacy_ids[p["acronym"]], p["name"], p["acronym"], p["type"])
        for p in parties
    ]
    flush(session, stmts["candidacy"], cand_rows)

    # Simulación
    rows = {k: [] for k in (
        "stationResult", "record", "minutes", "incident",
    )}
    mun_totals = defaultdict(lambda: [0] * len(parties))
    prov_totals = defaultdict(lambda: [0] * len(parties))
    national = [0] * len(parties)
    total_emitted = 0

    window = timedelta(hours=3)  # 20:00 - 23:00
    for st in stations:
        rng = random.Random(f"{SEED}:timing:{st['stationId']}")
        st["_start"] = election_date + timedelta(minutes=rng.randint(0, 60))
        st["_end"] = election_date + window

        result = simulate_station(
            st, parties, {"mean": turnout["mean"], "std": turnout["std"]}, st["census"]
        )
        if result is None:
            continue
        counts, records, scrutiny_date, total_votes = result
        total_emitted += sum(counts)
        prov = int(st["provinceId"])
        mun = int(st["municipalityId"])

        for idx, votes in enumerate(counts):
            national[idx] += votes
            if votes <= 0:
                continue
            cid = candidacy_ids[parties[idx]["acronym"]]
            rows["stationResult"].append(
                (process_id, prov, mun, st["stationId"], cid, votes, scrutiny_date)
            )
            mun_totals[(prov, mun)][idx] += votes
            prov_totals[prov][idx] += votes

        for rec in records:
            cid = candidacy_ids[rec["candidacy"]["acronym"]]
            rows["record"].append(
                (
                    process_id, prov, mun, st["stationId"], cid,
                    uuid.uuid4(),  # recordId
                    rec["sequence"], rec["scrutiny_date"], rec["total_votes"], rec["votes"],
                )
            )

        # Electoral minutes
        doc_hash = hashlib.sha256(
            f"{st['stationId']}|{total_votes}|{sum(counts)}".encode()
        ).hexdigest()
        rows["minutes"].append(
            (
                process_id, prov, mun, st["stationId"], uuid.uuid4(),
                scrutiny_date,
                scrutiny_date + timedelta(minutes=rng.randint(10, 120)),
                "COMPUTED" if rng.random() < 0.9 else "RECEIVED",
                doc_hash,
                1,
            )
        )

        # Incidencias (~2% de las mesas)
        if rng.random() < 0.02:
            rows["incident"].append(
                (
                    process_id, prov, mun, st["stationId"], uuid.uuid4(),
                    rng.choice(INCIDENT_REASONS),
                    election_date + timedelta(minutes=rng.randint(0, 180)),
                    "OPEN" if rng.random() < 0.5 else "RESOLVED",
                )
            )

    # Agregados
    for (prov, mun), totals in mun_totals.items():
        for idx, votes in enumerate(totals):
            if votes > 0:
                rows.setdefault("municipalityResult", []).append(
                    (process_id, prov, mun, candidacy_ids[parties[idx]["acronym"]], votes)
                )
    for prov, totals in prov_totals.items():
        for idx, votes in enumerate(totals):
            if votes > 0:
                rows.setdefault("provinceResult", []).append(
                    (process_id, prov, candidacy_ids[parties[idx]["acronym"]], votes)
                )
    # Resultados por candidatura (una fila por candidatura y mesa)
    for (process_id_, prov, mun, station_id, cid, votes, _) in rows["stationResult"]:
        rows.setdefault("candidacyResult", []).append(
            (process_id_, cid, prov, mun, station_id, votes)
        )

    # Resumen de votos en blanco y nulos para la consulta Q7.
    total_votes = sum(national)
    for idx, party in enumerate(parties):
        if party["type"] not in ("BLANK", "NULL"):
            continue
        votes = national[idx]
        percentage = round(votes * 100.0 / total_votes, 2) if total_votes else 0.0
        rows.setdefault("voteTypeResult", []).append(
            (process_id, party["type"], votes, total_votes, percentage)
        )

    print("[3] Insertando en Cassandra...")
    for key in (
        "stationResult", "municipalityResult", "provinceResult",
        "candidacyResult", "voteTypeResult", "record", "minutes", "incident",
    ):
        flush(session, stmts[key], rows.get(key, []))
        print(f"    {key}: {len(rows.get(key, []))} filas")

    # Resumen nacional
    print("[4] Resultado nacional simulado:")
    valid = sum(national)
    for idx, p in enumerate(parties):
        pct = national[idx] / valid * 100 if valid else 0
        print(f"    {p['acronym']:<8} {national[idx]:>10,}  {pct:5.2f}%")
    print(f"    {'TOTAL':<8} {valid:>10,} votos emitidos")
    print(f"    mesas procesadas: {len(stations)}")

    cluster.shutdown()


if __name__ == "__main__":
    main()
