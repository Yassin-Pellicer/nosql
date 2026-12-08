"""
=====================================================================
 draw.py — Electoral draw system (full example flow)
=====================================================================
Connects Neo4j (census / territorial structure) and MongoDB (draw
module) and runs the 5 phases of the draw. The draw is PER POLLING
STATION: each station picks its 9 members (3 titular + 6 substitute)
among the eligible people of its section.

The whole pipeline can be restricted to ONE or SEVERAL provinces with
the optional `provinces` argument (province ids like "46" or names like
"Valencia/València"). When omitted, every province is processed.

Field and collection names follow the UML (English):

  Draw         (draws)         drawId, processId, stationId, executionDate,
                               algorithm, seed, populationHash, resultHash, status
  Assignment   (assignments)   assignmentId, drawId, personId, stationId,
                               role, type, order, status
  Notification (notifications) notificationId, assignmentId, sendDate, status
  Excuse       (excuses)      excuseId, assignmentId, reason, requestDate, status
  Person       (persons)       personId, name, surname1, surname2, age, sectionId

  Enums: StationRole {PRESIDENT, MEMBER_1, MEMBER_2}
         AssignmentType {PRIMARY, SUBSTITUTE}

Phases:
  1. ELIGIBLE   : read people aged >= 18 (with their section) from Neo4j,
                  optionally limited to some provinces, save them to a JSON
                  file and sync them to MongoDB "persons".
  2. DRAW       : for EACH polling station, deterministically select its
                  9 members (seed + hashes) and record one Draw per station.
                  The stations of a section share a disjoint pool, so nobody
                  is assigned to two tables. The generator creates 1, 2 or 3
                  stations per section depending on its eligible population.
  3. ASSIGNMENTS: assign roles per station (president / members, titular /
                  substitute) and store them in "assignments".
  4. NOTIFICATIONS: create one notification per assignment.
  5. EXCUSES    : record mock excuses (5% of the assignments).

Connections (no authentication, lab environment):
  - Neo4j  : bolt://localhost:7687   (database "elections")
  - MongoDB: replica set "rsElectoral" at localhost:27017..27022

Dependencies:
  pip install neo4j pymongo

Run:
  python3 draw/draw.py                 # all provinces
  python3 draw/draw.py 46              # only Valencia
  python3 draw/draw.py 46 03           # Valencia + Alicante
=====================================================================
"""

import hashlib
import json
import math
import random
import sys
import uuid
from datetime import datetime, timezone
from pathlib import Path

from neo4j import GraphDatabase
from pymongo import MongoClient, ReplaceOne # type: ignore

# ---------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------
NEO4J_URI = "bolt://localhost:7687"
NEO4J_DB = "elections"

MONGO_URI = (
    "mongodb://localhost:27017,localhost:27018,localhost:27019,"
    "localhost:27020,localhost:27021,localhost:27022/"
    "draw_module?replicaSet=rsElectoral"
)

ELIGIBLES_FILE = Path(__file__).resolve().parent / "eligibles.json"  # intermediate file with the eligible people
SEED = 20261129  # base seed => reproducible draw
PROCESS_ID = "GE-2026-29N"  # example election process

# UML enums
ROLES = ["PRESIDENT", "MEMBER_1", "MEMBER_2"]  # StationRole
N_TITULAR = 3  # 1 president + 2 members
N_SUBSTITUTE_PER_ROLE = 2  # 2 substitutes per role => 6
N_PER_STATION = N_TITULAR + len(ROLES) * N_SUBSTITUTE_PER_ROLE  # 9 per station


def sha256(text: str) -> str:
    """SHA-256 hash of a string (for the audit hashes)."""
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def _seed_for(station_id: str) -> str:
    """Deterministic seed per polling station (same station => same draw)."""
    return f"{SEED}:{station_id}"


def _assignment(draw_id, station_id, person, role, type_, order):
    """Build an Assignment document."""
    return {
        "assignmentId": str(uuid.uuid4()),
        "drawId": draw_id,
        "personId": person["personId"],
        "stationId": station_id,
        "role": role,
        "type": type_,
        "order": order,
        "status": "PROVISIONAL",
    }


def _normalize_provinces(provinces):
    """Accept None, a single string or a list; return a list (possibly empty)."""
    if provinces is None:
        return []
    if isinstance(provinces, str):
        return [provinces]
    return list(provinces)


def phase1_eligible(neo_driver, db, provinces=None):
    """
    PHASE 1 — ELIGIBLE
    Read people aged >= 18 (with their section) from Neo4j, optionally
    restricted to one or several provinces, save them to a JSON file and
    sync them to MongoDB ("persons").

    provinces:
      None          -> all provinces
      "46"          -> a single province (id or name)
      ["46", "03"]  -> several provinces (ids and/or names)
    """
    provinces = _normalize_provinces(provinces)

    province_filter = ""
    params = {}
    if provinces:
        province_filter = "AND (pr.provinceId IN $provinces OR pr.name IN $provinces) "
        params["provinces"] = provinces

    query = (
        "MATCH (p:Person)-[:REGISTERED_IN]->(s:ElectoralSection)"
        "<-[:CONTAINS]-(m:Municipality)-[:BELONGS_TO]->(pr:Province) "
        "WHERE p.age >= 18 "
        + province_filter
        + "RETURN p.personId AS personId, p.name AS name, p.surname1 AS surname1, "
        "p.surname2 AS surname2, p.age AS age, s.sectionId AS sectionId, "
        "pr.provinceId AS provinceId "
        "ORDER BY p.personId"
    )
    records, _, _ = neo_driver.execute_query(
        query, parameters_=params, database_=NEO4J_DB
    )
    eligible = [dict(r) for r in records]

    # 1a) Save to a JSON file (chosen format: readable and portable).
    with open(ELIGIBLES_FILE, "w", encoding="utf-8") as f:
        json.dump(eligible, f, ensure_ascii=False, indent=2)

    # 1b) Sync to MongoDB ("persons").
    if eligible:
        docs = [
            {
                "personId": e["personId"],
                "name": e["name"],
                "surname1": e["surname1"],
                "surname2": e["surname2"],
                "age": e["age"],
                "sectionId": e["sectionId"],
            }
            for e in eligible
        ]
        db.persons.bulk_write(
            [ReplaceOne({"personId": d["personId"]}, d, upsert=True) for d in docs]
        )

    scope = f"provinces={provinces}" if provinces else "all provinces"
    print(
        f"[1] Eligible: {len(eligible)} people ({scope}) -> {ELIGIBLES_FILE} and MongoDB.persons"
    )
    return eligible


def phase2_draw(neo_driver, db, eligible, provinces=None):
    """
    PHASE 2 — DRAW (per polling station)
    For EACH polling station, deterministically select its 9 members among
    the eligible people of its section (seed + hashes) and record one Draw
    per station in the "draws" collection.

    The stations of the same section share a single pool without replacement:
    a person is never selected for two tables. The station generator creates
    only as many stations as the section's eligible population can fill
    (1 station below 18 eligible people, 2 below 27, 3 otherwise), so no
    fallback outside the section is ever needed.

    `provinces` restricts the stations to those provinces (None = all).
    """
    provinces = _normalize_provinces(provinces)

    if provinces:
        query = (
            "MATCH (pr:Province)<-[:BELONGS_TO]-(m:Municipality)"
            "-[:CONTAINS]->(s:ElectoralSection)-[:CONTAINS]->(ps:PollingStation) "
            "WHERE pr.provinceId IN $provinces OR pr.name IN $provinces "
            "RETURN ps.stationId AS stationId, s.sectionId AS sectionId "
            "ORDER BY ps.stationId"
        )
        params = {"provinces": provinces}
    else:
        query = (
            "MATCH (s:ElectoralSection)-[:CONTAINS]->(ps:PollingStation) "
            "RETURN ps.stationId AS stationId, s.sectionId AS sectionId "
            "ORDER BY ps.stationId"
        )
        params = {}

    records, _, _ = neo_driver.execute_query(
        query, parameters_=params, database_=NEO4J_DB
    )
    stations = [dict(r) for r in records]

    # Group eligible people by section.
    by_section = {}
    for e in eligible:
        by_section.setdefault(e["sectionId"], []).append(e)

    # Group stations by section (stations already come ordered by stationId).
    stations_by_section = {}
    for station in stations:
        stations_by_section.setdefault(station["sectionId"], []).append(station)

    # Disjoint allocation per section: the stations of a section consume a
    # single pool without replacement, so a person is never assigned to two
    # tables. The station generator guarantees enough eligible people per
    # section (1, 2 or 3 stations depending on its eligible population).
    draw_docs = []
    results = []  # [{drawId, stationId, selected}]
    empty = 0

    for section_id in sorted(stations_by_section):
        section_stations = sorted(
            stations_by_section[section_id], key=lambda s: s["stationId"]
        )
        pool = by_section.get(section_id, [])
        used_in_section = set()

        for station in section_stations:
            available = [e for e in pool if e["personId"] not in used_in_section]
            if not available:
                empty += 1
                continue

            rng = random.Random(_seed_for(station["stationId"]))
            k = min(N_PER_STATION, len(available))
            selected = rng.sample(available, k)
            used_in_section.update(p["personId"] for p in selected)

            ordered_ids = sorted(e["personId"] for e in pool)
            population_hash = sha256("|".join(ordered_ids))
            result_hash = sha256("|".join(p["personId"] for p in selected))

            draw_id = str(uuid.uuid4())
            draw_docs.append(
                {
                    "drawId": draw_id,
                    "processId": PROCESS_ID,
                    "stationId": station["stationId"],
                    "executionDate": datetime.now(timezone.utc),
                    "algorithm": (
                        "random.Random(seed) + sample without replacement "
                        "across the section's stations"
                    ),
                    "seed": _seed_for(station["stationId"]),
                    "populationHash": population_hash,
                    "resultHash": result_hash,
                    "status": "EXECUTED",
                }
            )
            results.append(
                {
                    "drawId": draw_id,
                    "stationId": station["stationId"],
                    "selected": selected,
                }
            )

    if draw_docs:
        db.draws.insert_many(draw_docs)

    print(
        f"[2] Draw: {len(stations)} stations, {len(draw_docs)} draws "
        f"({empty} stations without eligible people)"
    )
    return results


def phase3_assignments(db, results):
    """
    PHASE 3 — ASSIGNMENTS
    For each station: 3 titular (president + 2 members) and 6 substitutes
    (2 per role). Stored in the "assignments" collection.
    """
    docs = []
    for r in results:
        selected = r["selected"]
        # Titular: first 3 selected.
        for i, person in enumerate(selected[:N_TITULAR]):
            docs.append(
                _assignment(
                    r["drawId"], r["stationId"], person, ROLES[i], "PRIMARY", i + 1
                )
            )
        # Substitutes: next 6, 2 per role.
        idx = N_TITULAR
        for role in ROLES:
            for order in range(1, N_SUBSTITUTE_PER_ROLE + 1):
                if idx < len(selected):
                    docs.append(
                        _assignment(
                            r["drawId"],
                            r["stationId"],
                            selected[idx],
                            role,
                            "SUBSTITUTE",
                            order,
                        )
                    )
                    idx += 1

    if docs:
        db.assignments.insert_many(docs)

    print(f"[3] Assignments: {len(docs)} stored in MongoDB.assignments")
    return docs


def phase4_notifications(db, assignments):
    """
    PHASE 4 — NOTIFICATIONS
    Create one notification per assignment and store it in "notifications".
    """
    docs = [
        {
            "notificationId": str(uuid.uuid4()),
            "assignmentId": a["assignmentId"],
            "sendDate": datetime.now(timezone.utc),
            "status": "SENT",
        }
        for a in assignments
    ]

    if docs:
        db.notifications.insert_many(docs)

    print(f"[4] Notifications: {len(docs)} sent")


def phase5_excuses(db, assignments):
    """
    PHASE 5 — EXCUSES (mock)
    5% of titular assignments (PRIMARY) and 1% of substitute assignments
    (SUBSTITUTE) get an excuse (rounded up independently) in "excuses".
    """
    rng = random.Random(SEED + 1)  # different seed than the draw

    titulares = [a for a in assignments if a["type"] == "PRIMARY"]
    suplentes = [a for a in assignments if a["type"] == "SUBSTITUTE"]

    n_titulares = min(math.ceil(len(titulares) * 0.05), len(titulares))
    n_suplentes = min(math.ceil(len(suplentes) * 0.01), len(suplentes))

    chosen = rng.sample(titulares, k=n_titulares) + rng.sample(
        suplentes, k=n_suplentes
    )

    reasons = [
        "Medical reason",
        "Work relocation",
        "Family responsibilities",
        "Stay abroad",
    ]

    docs = [
        {
            "excuseId": str(uuid.uuid4()),
            "assignmentId": a["assignmentId"],
            "reason": rng.choice(reasons),
            "requestDate": datetime.now(timezone.utc),
            "status": "PENDING",
        }
        for a in chosen
    ]

    if docs:
        db.excuses.insert_many(docs)

    print(
        f"[5] Excuses: {len(docs)} recorded "
        f"({n_titulares} titulares = 5% of {len(titulares)}, "
        f"{n_suplentes} suplentes = 1% of {len(suplentes)})"
    )


def main():
    # Optional province filter from CLI: python3 draw/draw.py [province ...]
    provinces = sys.argv[1:] or None

    neo_driver = GraphDatabase.driver(NEO4J_URI, auth=None)
    mongo = MongoClient(MONGO_URI)
    db = mongo["draw_module"]

    try:
        eligible = phase1_eligible(neo_driver, db, provinces)
        results = phase2_draw(neo_driver, db, eligible, provinces)
        assignments = phase3_assignments(db, results)
        phase4_notifications(db, assignments)
        phase5_excuses(db, assignments)
        print("\nFlow completed.")
    finally:
        neo_driver.close()
        mongo.close()


if __name__ == "__main__":
    main()
