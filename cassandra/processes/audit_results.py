"""
audit_results.py — audita los resultados de cada partido cruzando las cuatro
tablas de agregados de Cassandra.

Para cada candidatura comprueba que el total de votos coincide en:
  resultsByStation, resultsByMunicipality, resultsByProvince y resultsByCandidacy

Uso:
  python3 processes/audit_results.py                 # proceso GE-2026-29N
  python3 processes/audit_results.py OTRO-PROCESO    # otro processId

Requiere: pip install cassandra-driver
"""

import sys

from cassandra.cluster import Cluster

CONTACT_POINTS = ["127.0.0.1"]
PORT = 9042
KEYSPACE = "electoral_system"
DEFAULT_PROCESS = "GE-2026-29N"

TABLES = [
    ("resultsByStation", "Station"),
    ("resultsByMunicipality", "Municipality"),
    ("resultsByProvince", "Province"),
    ("resultsByCandidacy", "Candidacy"),
]


def load_candidacies(session):
    rows = session.execute(
        f'SELECT "candidacyId", "acronym" FROM {KEYSPACE}."candidacies"'
    )
    return {row.candidacyId: row.acronym for row in rows}


def total_votes(session, table, process_id, candidacy_id):
    row = session.execute(
        f'SELECT SUM("votes") AS "totalVotes" FROM {KEYSPACE}."{table}" '
        f'WHERE "processId" = %s AND "candidacyId" = %s ALLOW FILTERING',
        (process_id, candidacy_id),
    ).one()
    return (row.totalVotes or 0) if row else 0


def print_table(headers, rows, footer=None):
    widths = [len(h) for h in headers]
    for row in rows:
        for i, value in enumerate(row):
            widths[i] = max(widths[i], len(str(value)))

    line = "-+-".join("-" * w for w in widths)
    print(line)
    print(" | ".join(h.ljust(w) for h, w in zip(headers, widths)))
    print(line)
    for row in rows:
        print(" | ".join(str(v).ljust(w) for v, w in zip(row, widths)))
    print(line)
    if footer:
        print(" | ".join(str(v).ljust(w) for v, w in zip(footer, widths)))


def main():
    process_id = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_PROCESS

    cluster = Cluster(CONTACT_POINTS, port=PORT)
    session = cluster.connect(KEYSPACE)

    try:
        candidacies = load_candidacies(session)
        totals = {
            label: {
                cid: total_votes(session, table, process_id, cid)
                for cid in candidacies
            }
            for table, label in TABLES
        }

        print(f"== Auditoría de resultados del proceso {process_id} ==")
        print(f"== Candidaturas: {', '.join(sorted(candidacies.values()))} ==\n")

        headers = ["Party"] + [label for _, label in TABLES] + ["Check"]
        rows = []
        all_ok = True

        for cid, acronym in sorted(candidacies.items(), key=lambda item: item[1]):
            values = [totals[label].get(cid, 0) for _, label in TABLES]
            same = len(set(values)) == 1
            all_ok = all_ok and same
            rows.append([acronym] + values + ["OK" if same else "MISMATCH"])

        global_totals = [sum(totals[label].values()) for _, label in TABLES]
        global_ok = len(set(global_totals)) == 1
        all_ok = all_ok and global_ok
        footer = ["TOTAL"] + global_totals + ["OK" if global_ok else "MISMATCH"]

        print_table(headers, rows, footer)
        print()
        print("RESULTADO:", "AUDITORIA OK" if all_ok else "HAY DISCREPANCIAS")
        return 0 if all_ok else 1
    finally:
        cluster.shutdown()


if __name__ == "__main__":
    raise SystemExit(main())
