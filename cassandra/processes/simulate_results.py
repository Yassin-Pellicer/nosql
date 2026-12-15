import argparse
import json
import math
import random
import uuid
from collections import Counter, defaultdict
from dataclasses import dataclass, field, fields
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
SCRUTINY_WINDOW = timedelta(hours=3)
BATCH_SIZE = 100

INCIDENT_REASONS = [
    "Delay in opening the polling station",
    "Census discrepancy",
    "Impugned ballot",
    "Counting device failure",
    "Replacement of a member during the scrutiny",
]

INSERT_COLUMNS = {
    "candidacies": ("Candidacy", (
        "processId", "candidacyId", "name", "acronym", "type",
    )),
    "candidacy_results": ("CANDIDACY_RECEIVES_VOTES_RECORD", (
        "processId", "candidacyId", "candidacyName", "candidacyAcronym",
        "provinceId", "municipalityId", "municipalityName", "stationId",
        "votes",
    )),
    "process_results": ("PROCESS_HAS_CANDIDACY_CANDIDACY", (
        "processId", "candidacyId", "candidacyName", "candidacyAcronym",
        "votes", "totalVotes", "percentage",
    )),
    "records": ("Record", (
        "processId", "provinceId", "municipalityId", "municipalityName",
        "stationId", "candidacyId", "candidacyName", "candidacyAcronym",
        "recordId", "sequence", "scrutinyDate", "totalVotes", "votes",
    )),
    "incidents": ("Incident", (
        "processId", "provinceId", "municipalityId", "municipalityName",
        "stationId", "incidentId", "description", "date", "status",
    )),
}


@dataclass(frozen=True)
class Party:
    acronym: str
    name: str
    type: str
    share: float


@dataclass(frozen=True)
class Config:
    process_id: str
    election_date: datetime
    turnout_mean: float
    turnout_std: float
    parties: list[Party]
    candidacy_ids: dict[str, uuid.UUID]


@dataclass
class Station:
    station_id: str
    section_id: str
    province_id: int
    municipality_id: int
    municipality_name: str
    eligible: int
    census: int = 0
    start: datetime | None = None
    end: datetime | None = None


@dataclass(frozen=True)
class Record:
    party_index: int
    sequence: int
    scrutiny_date: datetime
    total_votes: int
    votes: int


@dataclass
class StationOutcome:
    counts: list[int]
    records: list[Record]
    total_votes: int


@dataclass
class RowBuffer:
    candidacies: list = field(default_factory=list)
    candidacy_results: list = field(default_factory=list)
    process_results: list = field(default_factory=list)
    records: list = field(default_factory=list)
    incidents: list = field(default_factory=list)

    def flush(self, session, statements, concurrency=64):
        for batch in fields(self):
            rows = getattr(self, batch.name)
            if rows:
                execute_concurrent(
                    session,
                    [(statements[batch.name], row) for row in rows],
                    concurrency=concurrency,
                    raise_on_first_error=True,
                )


def load_config(path) -> Config:
    with open(path, encoding="utf-8") as f:
        cfg = json.load(f)

    process_id = cfg["processId"]
    raw_parties = cfg["parties"]
    share_total = sum(p["share"] for p in raw_parties)
    parties = [
        Party(p["acronym"], p["name"], p["type"], p["share"] / share_total)
        for p in raw_parties
    ]
    turnout = cfg.get("turnout", {"mean": 0.75, "std": 0.03})

    return Config(
        process_id=process_id,
        election_date=datetime.fromisoformat(cfg["electionDate"] + "T20:00:00+00:00"),
        turnout_mean=turnout["mean"],
        turnout_std=turnout["std"],
        parties=parties,
        candidacy_ids={
            p.acronym: uuid.uuid5(uuid.NAMESPACE_URL, f"{process_id}:{p.acronym}")
            for p in parties
        },
    )


def load_stations() -> list[Station]:
    query = (
        "MATCH (s:ElectoralSection)-[:CONTAINS]->(ps:PollingStation) "
        "MATCH (m:Municipality)-[:CONTAINS]->(s) "
        "MATCH (m)-[:BELONGS_TO]->(pr:Province) "
        "OPTIONAL MATCH (s)<-[:REGISTERED_IN]-(p:Person) "
        "WHERE p.age >= 18 "
        "WITH ps, s, m, pr, count(p) AS eligible "
        "RETURN ps.stationId AS stationId, s.sectionId AS sectionId, "
        "m.municipalityId AS municipalityId, m.name AS municipalityName, "
        "pr.provinceId AS provinceId, eligible "
        "ORDER BY ps.stationId"
    )
    driver = GraphDatabase.driver(NEO4J_URI, auth=None)
    try:
        with driver.session(database=NEO4J_DB) as session:
            return [
                Station(
                    station_id=row["stationId"],
                    section_id=row["sectionId"],
                    province_id=int(row["provinceId"]),
                    municipality_id=int(row["municipalityId"]),
                    municipality_name=row["municipalityName"],
                    eligible=row["eligible"],
                )
                for row in session.run(query)
            ]
    finally:
        driver.close()


def assign_censuses(stations: list[Station]):
    by_section = defaultdict(list)
    for station in stations:
        by_section[station.section_id].append(station)

    for section_stations in by_section.values():
        section_stations.sort(key=lambda s: s.station_id)
        base, extra = divmod(section_stations[0].eligible, len(section_stations))
        for index, station in enumerate(section_stations):
            station.census = base + (1 if index < extra else 0)


def allocate_votes(total, weights):
    floors = [int(math.floor(total * w)) for w in weights]
    remainder = total - sum(floors)
    order = sorted(
        range(len(weights)), key=lambda i: total * weights[i] - floors[i], reverse=True
    )
    for i in order[:remainder]:
        floors[i] += 1
    return floors


def simulate_station(station: Station, config: Config) -> StationOutcome | None:
    rng = random.Random(f"{SEED}:{station.station_id}")

    rate = min(0.95, max(0.45, rng.gauss(config.turnout_mean, config.turnout_std)))
    total_votes = int(round(station.census * rate))
    if total_votes <= 0:
        return None

    weights = [
        max(p.share, 1e-9) * math.exp(rng.gauss(0, NOISE_SIGMA))
        for p in config.parties
    ]
    weight_total = sum(weights)
    counts = allocate_votes(total_votes, [w / weight_total for w in weights])

    ballots = [i for i, count in enumerate(counts) for _ in range(count)]
    rng.shuffle(ballots)

    cumulative = [0] * len(config.parties)
    records = []
    for batch, offset in enumerate(range(0, len(ballots), BATCH_SIZE), start=1):
        chunk = ballots[offset : offset + BATCH_SIZE]
        when = min(station.start + timedelta(minutes=2 * batch), station.end)
        for party_index, count in Counter(chunk).items():
            cumulative[party_index] += count
            records.append(
                Record(party_index, batch, when, total_votes, cumulative[party_index])
            )

    return StationOutcome(counts, records, total_votes)


def maybe_incident(station: Station, config: Config, rng):
    if rng.random() >= 0.02:
        return None
    return (
        config.process_id,
        station.province_id,
        station.municipality_id,
        station.municipality_name,
        station.station_id,
        uuid.uuid4(),
        rng.choice(INCIDENT_REASONS),
        config.election_date + timedelta(minutes=rng.randint(0, 180)),
        "OPEN" if rng.random() < 0.5 else "RESOLVED",
    )


def collect_station(buffer: RowBuffer, station: Station, outcome: StationOutcome,
                    config: Config, timing_rng, national: list[int]):
    for party_index, votes in enumerate(outcome.counts):
        national[party_index] += votes
        if votes <= 0:
            continue
        party = config.parties[party_index]
        candidacy_id = config.candidacy_ids[party.acronym]
        buffer.candidacy_results.append((
            config.process_id, candidacy_id, party.name, party.acronym,
            station.province_id, station.municipality_id,
            station.municipality_name, station.station_id, votes,
        ))

    for record in outcome.records:
        party = config.parties[record.party_index]
        buffer.records.append((
            config.process_id, station.province_id, station.municipality_id,
            station.municipality_name, station.station_id,
            config.candidacy_ids[party.acronym], party.name, party.acronym,
            uuid.uuid4(), record.sequence, record.scrutiny_date,
            record.total_votes, record.votes,
        ))

    incident = maybe_incident(station, config, timing_rng)
    if incident is not None:
        buffer.incidents.append(incident)


def truncate_all(session):
    for table, _ in INSERT_COLUMNS.values():
        session.execute(f'TRUNCATE {KEYSPACE}."{table}"')


def prepare_statements(session):
    statements = {}
    for key, (table, columns) in INSERT_COLUMNS.items():
        quoted = ", ".join(f'"{column}"' for column in columns)
        marks = ", ".join(["?"] * len(columns))
        statements[key] = session.prepare(
            f'INSERT INTO {KEYSPACE}."{table}" ({quoted}) VALUES ({marks})'
        )
    return statements


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--reset", action="store_true")
    parser.add_argument("--limit", type=int, default=0)
    parser.add_argument("--config", default=str(PARTIES_FILE))
    args = parser.parse_args()

    config = load_config(args.config)
    stations = load_stations()
    if args.limit:
        stations = stations[: args.limit]
    assign_censuses(stations)

    cluster = Cluster(CASSANDRA_CONTACT_POINTS, port=CASSANDRA_PORT)
    session = cluster.connect(KEYSPACE)
    try:
        if args.reset:
            truncate_all(session)
        statements = prepare_statements(session)

        rows = RowBuffer(candidacies=[
            (config.process_id, config.candidacy_ids[p.acronym], p.name, p.acronym, p.type)
            for p in config.parties
        ])
        national = [0] * len(config.parties)

        for station in stations:
            timing_rng = random.Random(f"{SEED}:timing:{station.station_id}")
            station.start = config.election_date + timedelta(
                minutes=timing_rng.randint(0, 60)
            )
            station.end = config.election_date + SCRUTINY_WINDOW

            outcome = simulate_station(station, config)
            if outcome is not None:
                collect_station(rows, station, outcome, config, timing_rng, national)

        total_votes = sum(national)
        rows.process_results = [
            (
                config.process_id, config.candidacy_ids[party.acronym],
                party.name, party.acronym, votes, total_votes,
                round(votes * 100.0 / total_votes, 2) if total_votes else 0.0,
            )
            for party, votes in zip(config.parties, national)
        ]

        rows.flush(session, statements)
    finally:
        cluster.shutdown()

    summary = (
        ", ".join(
            f"{party.acronym} {national[i] / total_votes * 100:.1f}%"
            for i, party in enumerate(config.parties)
        )
        if total_votes
        else "no votes"
    )
    print(f"Simulated {len(stations)} stations, {total_votes:,} votes: {summary}")


if __name__ == "__main__":
    main()
