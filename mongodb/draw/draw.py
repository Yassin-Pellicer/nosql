import hashlib
import json
import math
import random
import sys
import uuid
from datetime import datetime, timezone
from pathlib import Path

from neo4j import GraphDatabase
from pymongo import MongoClient, ReplaceOne

NEO4J_URI = "bolt://localhost:7687"
NEO4J_DB = "elections"

MONGO_URI = (
    "mongodb://localhost:27017,localhost:27018,localhost:27019,"
    "localhost:27020,localhost:27021,localhost:27022/"
    "draw_module?replicaSet=rsElectoral"
)

ELIGIBLES_FILE = Path(__file__).resolve().parent / "eligibles.json"
SEED = 20261129
PROCESS_ID = "GE-2026-29N"

ROLES = ["PRESIDENT", "MEMBER_1", "MEMBER_2"]
N_TITULAR = 3
N_SUBSTITUTE_PER_ROLE = 2
N_PER_STATION = N_TITULAR + len(ROLES) * N_SUBSTITUTE_PER_ROLE


def sha256(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def _seed_for(station_id):
    return f"{SEED}:{station_id}"


def _assignment(draw_id, station_id, person, role, type_, order):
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
    if provinces is None:
        return []
    if isinstance(provinces, str):
        return [provinces]
    return list(provinces)


def phase1_eligible(neo_driver, db, provinces=None):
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

    with open(ELIGIBLES_FILE, "w", encoding="utf-8") as f:
        json.dump(eligible, f, ensure_ascii=False, indent=2)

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
    print(f"[1] Eligible: {len(eligible)} people ({scope})")
    return eligible


def phase2_draw(neo_driver, db, eligible, provinces=None):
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

    by_section = {}
    for e in eligible:
        by_section.setdefault(e["sectionId"], []).append(e)

    stations_by_section = {}
    for station in stations:
        stations_by_section.setdefault(station["sectionId"], []).append(station)

    draw_docs = []
    results = []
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

            population_hash = sha256("|".join(sorted(e["personId"] for e in pool)))
            result_hash = sha256("|".join(p["personId"] for p in selected))

            draw_id = str(uuid.uuid4())
            draw_docs.append(
                {
                    "drawId": draw_id,
                    "processId": PROCESS_ID,
                    "stationId": station["stationId"],
                    "executionDate": datetime.now(timezone.utc),
                    "algorithm": "random.Random(seed) + sample without replacement",
                    "seed": _seed_for(station["stationId"]),
                    "populationHash": population_hash,
                    "resultHash": result_hash,
                    "status": "EXECUTED",
                }
            )
            results.append(
                {"drawId": draw_id, "stationId": station["stationId"], "selected": selected}
            )

    if draw_docs:
        db.draws.insert_many(draw_docs)

    print(
        f"[2] Draw: {len(stations)} stations, {len(draw_docs)} draws "
        f"({empty} stations without eligible people)"
    )
    return results


def phase3_assignments(db, results):
    docs = []
    for r in results:
        selected = r["selected"]
        for i, person in enumerate(selected[:N_TITULAR]):
            docs.append(
                _assignment(r["drawId"], r["stationId"], person, ROLES[i], "PRIMARY", i + 1)
            )
        idx = N_TITULAR
        for role in ROLES:
            for order in range(1, N_SUBSTITUTE_PER_ROLE + 1):
                if idx < len(selected):
                    docs.append(
                        _assignment(
                            r["drawId"], r["stationId"], selected[idx], role, "SUBSTITUTE", order
                        )
                    )
                    idx += 1

    if docs:
        db.assignments.insert_many(docs)

    print(f"[3] Assignments: {len(docs)}")
    return docs


def phase4_notifications(db, assignments):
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

    print(f"[4] Notifications: {len(docs)}")


def phase5_excuses(db, assignments):
    rng = random.Random(SEED + 1)

    titulars = [a for a in assignments if a["type"] == "PRIMARY"]
    subs = [a for a in assignments if a["type"] == "SUBSTITUTE"]

    n_titulars = min(math.ceil(len(titulars) * 0.05), len(titulars))
    n_subs = min(math.ceil(len(subs) * 0.01), len(subs))

    chosen = rng.sample(titulars, k=n_titulars) + rng.sample(subs, k=n_subs)

    reasons = ["Medical reason", "Work relocation", "Family responsibilities", "Stay abroad"]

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
        f"[5] Excuses: {len(docs)} "
        f"({n_titulars} titulars of {len(titulars)}, {n_subs} substitutes of {len(subs)})"
    )


def main():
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
    finally:
        neo_driver.close()
        mongo.close()


if __name__ == "__main__":
    main()
