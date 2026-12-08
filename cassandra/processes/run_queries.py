import re
import sys
from pathlib import Path

from cassandra.cluster import Cluster # type: ignore

CONTACT_POINTS = ["127.0.0.1"]
PORT = 9042
KEYSPACE = "electoral_system"

BASE_DIR = Path(__file__).resolve().parent
QUERIES_FILE = BASE_DIR.parent / "dbcode" / "queries.cql"


def parse_statements(text):
    statements = []
    comments = []
    buf = []

    for line in text.splitlines():
        stripped = line.strip()
        if stripped.startswith("--"):
            comments.append(stripped[2:].strip())
            continue
        if not stripped:
            continue
        buf.append(line)
        if ";" in stripped:
            stmt = "\n".join(buf).split(";")[0].strip()
            title = next(
                (c for c in comments if re.match(r"^Q\d+\.", c)),
                next((c for c in comments if c), ""),
            )
            statements.append((title, stmt))
            buf = []
            comments = []

    return statements


def load_candidacies(session):
    rows = session.execute(
        f'SELECT "candidacyId", "acronym" FROM {KEYSPACE}."Candidacy"'
    )
    return {row.candidacyId: row.acronym for row in rows}


def print_rows(rows, candidacy_names):
    columns = list(rows.column_names)

    def value_of(row, column):
        value = getattr(row, column)
        if column == "candidacyId":
            return candidacy_names.get(value, str(value))
        return "NULL" if value is None else str(value)

    data = [[value_of(row, c) for c in columns] for row in rows]

    widths = [len(c) for c in columns]
    for row in data:
        for i, value in enumerate(row):
            widths[i] = max(widths[i], len(value))

    line = "-+-".join("-" * w for w in widths)
    print(line)
    print(" | ".join(c.ljust(w) for c, w in zip(columns, widths)))
    print(line)
    for row in data:
        print(" | ".join(v.ljust(w) for v, w in zip(row, widths)))
    print(line)
    print(f"({len(data)} rows)")


def main():
    query_file = Path(sys.argv[1]) if len(sys.argv) > 1 else QUERIES_FILE
    if not query_file.is_absolute():
        query_file = (Path.cwd() / query_file).resolve()

    if not query_file.exists():
        print(f"ERROR: file not found '{query_file}'", file=sys.stderr)
        return 1

    statements = parse_statements(query_file.read_text(encoding="utf-8"))
    if not statements:
        print("ERROR: no queries found", file=sys.stderr)
        return 1

    cluster = Cluster(CONTACT_POINTS, port=PORT)
    session = cluster.connect(KEYSPACE)
    candidacy_names = load_candidacies(session)

    print(f"Running '{query_file.name}' against {KEYSPACE} ({len(statements)} queries)")
    if candidacy_names:
        print(f"Candidacies: {', '.join(sorted(candidacy_names.values()))}")

    try:
        for index, (title, stmt) in enumerate(statements, start=1):
            print(f"\n== {index}. {title} ==")
            try:
                print_rows(session.execute(stmt), candidacy_names)
            except Exception as exc:
                print(f"ERROR in query {index}: {exc}", file=sys.stderr)
                return 1
    finally:
        cluster.shutdown()

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
