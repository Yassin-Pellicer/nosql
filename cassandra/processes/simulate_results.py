import argparse
import hashlib
import json
import math
import random
import uuid
from collections import Counter, defaultdict
from datetime import datetime, timedelta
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
NOISE_SIGMA = 0.30

TABLES = [
    "Candidacy",
    "RecordByStation",
    "RecordByMunicipality",
    "RecordByProvince",
    "RecordByCandidacy",
    "VoteByType",
    "Record",
    "ElectoralMinute",
    "Incident",
]

INCIDENT_REASONS = [
    "Delay in opening the polling station",
    "Census discrepancy",
    "Impugned ballot",
    "Counting device failure",
    "Replacement of a member during the scrutiny",
]


def load_config(path):
    with open(path, encoding="utf-8") as f:
        cfg = json.load(f)

    process_id = cfg["processId"]
    election_date = datetime.fromisoformat(cfg["electionDate"] + "T20:00:00+00:00")
    turnout = cfg.get("turnout", {"mean": 0.75, "std": 0.03})
    parties = cfg["parties"]

    total = sum(p["share"] for p in parties)
    for p in parties:
        p["share"] /= total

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
        "m.municipalityId AS municipalityId, pr.provinceId AS provinceId, eligible "
        "ORDER BY ps.stationId"
    )
    with neo.session(database=NEO4J_DB) as session:
        return [dict(r) for r in session.run(query)]


def allocate_votes(total, weights):
    floors = [int(math.floor(total * w)) for w in weights]
    remainder = total - sum(floors)
    order = sorted(
        range(len(weights)), key=lambda i: total * weights[i] - floors[i], reverse=True
    )
    for i in order[:remainder]:
        floors[i] += 1
    return floors


def simulate_station(station, parties, turnout, census):
    rng = random.Random(f"{SEED}:{station['stationId']}")

    rate = min(0.95, max(0.45, rng.gauss(turnout["mean"], turnout["std"])))
    total_votes = int(round(census * rate))
    if total_votes <= 0:
        return None

    weights = [
        max(p["share"], 1e-9) * math.exp(rng.gauss(0, NOISE_SIGMA)) for p in parties
    ]
    total = sum(weights)
    weights = [w / total for w in weights]

    counts = allocate_votes(total_votes, weights)

    ballots = [i for i, c in enumerate(counts) for _ in range(c)]
    rng.shuffle(ballots)

    start = station["_start"]
    cumulative = [0] * len(parties)
    records = []
    for batch, offset in enumerate(range(0, len(ballots), 100), start=1):
        chunk = ballots[offset : offset + 100]
        when = min(start + timedelta(minutes=2 * batch), station["_end"])
        for idx, n in Counter(chunk).items():
            cumulative[idx] += n
            records.append(
                {
                    "candidacy": parties[idx],
                    "sequence": batch,
                    "scrutiny_date": when,
                    "total_votes": total_votes,
                    "votes": cumulative[idx],
                }
            )

    return counts, records, total_votes


def truncate_all(session):
    for table in TABLES:
        session.execute(f'TRUNCATE {KEYSPACE}."{table}"')


def prepare_statements(session):
    return {
        "candidacy": session.prepare(
            f'INSERT INTO {KEYSPACE}."Candidacy" '
            '("processId", "candidacyId", "name", "acronym", "type") VALUES (?, ?, ?, ?, ?)'
        ),
        "stationResult": session.prepare(
            f'INSERT INTO {KEYSPACE}."RecordByStation" '
            '("processId", "provinceId", "municipalityId", "stationId", '
            '"candidacyId", "votes", "scrutinyDate") VALUES (?, ?, ?, ?, ?, ?, ?)'
        ),
        "municipalityResult": session.prepare(
            f'INSERT INTO {KEYSPACE}."RecordByMunicipality" '
            '("processId", "provinceId", "municipalityId", "candidacyId", "votes") VALUES (?, ?, ?, ?, ?)'
        ),
        "provinceResult": session.prepare(
            f'INSERT INTO {KEYSPACE}."RecordByProvince" '
            '("processId", "provinceId", "candidacyId", "votes") VALUES (?, ?, ?, ?)'
        ),
        "candidacyResult": session.prepare(
            f'INSERT INTO {KEYSPACE}."RecordByCandidacy" '
            '("processId", "candidacyId", "provinceId", "municipalityId", '
            '"stationId", "votes") VALUES (?, ?, ?, ?, ?, ?)'
        ),
        "voteTypeResult": session.prepare(
            f'INSERT INTO {KEYSPACE}."VoteByType" '
            '("processId", "type", "votes", "totalVotes", "percentage") VALUES (?, ?, ?, ?, ?)'
        ),
        "record": session.prepare(
            f'INSERT INTO {KEYSPACE}."Record" '
            '("processId", "provinceId", "municipalityId", "stationId", "candidacyId", '
            '"recordId", "sequence", "scrutinyDate", "totalVotes", "votes") '
            "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
        ),
        "minutes": session.prepare(
            f'INSERT INTO {KEYSPACE}."ElectoralMinute" '
            '("processId", "provinceId", "municipalityId", "stationId", '
            '"minuteId", "scrutinyDate", "receptionDate", "status", '
            '"documentHash", "version") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'
        ),
        "incident": session.prepare(
            f'INSERT INTO {KEYSPACE}."Incident" '
            '("processId", "provinceId", "municipalityId", "stationId", '
            '"incidentId", "description", "date", "status") VALUES (?, ?, ?, ?, ?, ?, ?, ?)'
        ),
    }


def flush(session, stmt, rows, concurrency=64):
    if rows:
        execute_concurrent(
            session,
            [(stmt, params) for params in rows],
            concurrency=concurrency,
            raise_on_first_error=True,
        )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--reset", action="store_true")
    parser.add_argument("--limit", type=int, default=0)
    parser.add_argument("--config", default=str(PARTIES_FILE))
    args = parser.parse_args()

    process_id, election_date, turnout, parties = load_config(args.config)
    candidacy_ids = {
        p["acronym"]: uuid.uuid5(uuid.NAMESPACE_URL, f"{process_id}:{p['acronym']}")
        for p in parties
    }

    neo = GraphDatabase.driver(NEO4J_URI, auth=None)
    stations = get_stations(neo)
    neo.close()

    if args.limit:
        stations = stations[: args.limit]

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
        truncate_all(session)

    stmts = prepare_statements(session)
    flush(
        session,
        stmts["candidacy"],
        [
            (
                process_id,
                candidacy_ids[p["acronym"]],
                p["name"],
                p["acronym"],
                p["type"],
            )
            for p in parties
        ],
    )

    rows = {
        k: []
        for k in (
            "stationResult",
            "municipalityResult",
            "provinceResult",
            "candidacyResult",
            "voteTypeResult",
            "record",
            "minutes",
            "incident",
        )
    }
    mun_totals = defaultdict(lambda: [0] * len(parties))
    prov_totals = defaultdict(lambda: [0] * len(parties))
    national = [0] * len(parties)

    window = timedelta(hours=3)
    for st in stations:
        rng = random.Random(f"{SEED}:timing:{st['stationId']}")
        st["_start"] = election_date + timedelta(minutes=rng.randint(0, 60))
        st["_end"] = election_date + window

        result = simulate_station(st, parties, turnout, st["census"])
        if result is None:
            continue
        counts, records, total_votes = result
        scrutiny_date = st["_start"]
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
            rows["record"].append(
                (
                    process_id,
                    prov,
                    mun,
                    st["stationId"],
                    candidacy_ids[rec["candidacy"]["acronym"]],
                    uuid.uuid4(),
                    rec["sequence"],
                    rec["scrutiny_date"],
                    rec["total_votes"],
                    rec["votes"],
                )
            )

        rows["minutes"].append(
            (
                process_id,
                prov,
                mun,
                st["stationId"],
                uuid.uuid4(),
                scrutiny_date,
                scrutiny_date + timedelta(minutes=rng.randint(10, 120)),
                "COMPUTED" if rng.random() < 0.9 else "RECEIVED",
                hashlib.sha256(
                    f"{st['stationId']}|{total_votes}|{sum(counts)}".encode()
                ).hexdigest(),
                1,
            )
        )

        if rng.random() < 0.02:
            rows["incident"].append(
                (
                    process_id,
                    prov,
                    mun,
                    st["stationId"],
                    uuid.uuid4(),
                    rng.choice(INCIDENT_REASONS),
                    election_date + timedelta(minutes=rng.randint(0, 180)),
                    "OPEN" if rng.random() < 0.5 else "RESOLVED",
                )
            )

    for (prov, mun), totals in mun_totals.items():
        for idx, votes in enumerate(totals):
            if votes > 0:
                rows["municipalityResult"].append(
                    (
                        process_id,
                        prov,
                        mun,
                        candidacy_ids[parties[idx]["acronym"]],
                        votes,
                    )
                )
    for prov, totals in prov_totals.items():
        for idx, votes in enumerate(totals):
            if votes > 0:
                rows["provinceResult"].append(
                    (process_id, prov, candidacy_ids[parties[idx]["acronym"]], votes)
                )
    for pid, prov, mun, station_id, cid, votes, _ in rows["stationResult"]:
        rows["candidacyResult"].append((pid, cid, prov, mun, station_id, votes))

    total_votes = sum(national)
    for idx, party in enumerate(parties):
        if party["type"] in ("BLANK", "NULL"):
            rows["voteTypeResult"].append(
                (
                    process_id,
                    party["type"],
                    national[idx],
                    total_votes,
                    (
                        round(national[idx] * 100.0 / total_votes, 2)
                        if total_votes
                        else 0.0
                    ),
                )
            )

    for key, data in rows.items():
        flush(session, stmts[key], data)

    summary = (
        ", ".join(
            f"{p['acronym']} {national[i] / total_votes * 100:.1f}%"
            for i, p in enumerate(parties)
        )
        if total_votes
        else "no votes"
    )
    print(f"Simulated {len(stations)} stations, {total_votes:,} votes: {summary}")

    cluster.shutdown()


if __name__ == "__main__":
    main()
