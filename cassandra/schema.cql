-- ============================================================
-- Scrutiny module schema (Cassandra / keyspace: electoral_system)
--
-- Identifiers follow the UML (English, camelCase):
--   processId     TEXT  ElectionProcess.processId
--   stationId     TEXT  processId + municipalityId + sectionCode + stationCode
--   candidacyId   UUID  Candidacy.candidacyId (BLANK/NULL are pseudo-candidacies)
--   recordId      UUID  Record.recordId
--
-- Identifiers with uppercase letters are double-quoted so that Cassandra
-- preserves the exact UML casing.
--
-- Run against one node of the cluster:
--   cqlsh <ip-nodo-cassandra> 9042 -f schema.cql
-- ============================================================

CREATE KEYSPACE IF NOT EXISTS electoral_system
WITH replication = {
    'class': 'NetworkTopologyStrategy',
    'datacenter1': 6
};

-- Candidacy (UML class Candidacy)
CREATE TABLE IF NOT EXISTS electoral_system."candidacies" (
    "processId"      TEXT,
    "candidacyId"    UUID,
    "name"           TEXT,
    "acronym"        TEXT,
    "type"           TEXT,   -- PARTY | BLANK | NULL
    PRIMARY KEY (("processId"), "candidacyId")
);

-- Q1: final results of one polling station (votes per candidacy)
CREATE TABLE IF NOT EXISTS electoral_system."resultsByStation" (
    "processId"      TEXT,
    "provinceId"     INT,
    "municipalityId" INT,
    "stationId"      TEXT,
    "candidacyId"    UUID,
    "votes"          BIGINT,
    "scrutinyDate"   TIMESTAMP,
    PRIMARY KEY (
        ("processId", "provinceId", "municipalityId"),
        "stationId",
        "candidacyId"
    )
);

-- Q2: municipality aggregate per candidacy
CREATE TABLE IF NOT EXISTS electoral_system."resultsByMunicipality" (
    "processId"      TEXT,
    "provinceId"     INT,
    "municipalityId" INT,
    "candidacyId"    UUID,
    "votes"          BIGINT,
    PRIMARY KEY (
        ("processId", "provinceId", "municipalityId"),
        "candidacyId"
    )
);

-- Q3: province aggregate per candidacy
CREATE TABLE IF NOT EXISTS electoral_system."resultsByProvince" (
    "processId"      TEXT,
    "provinceId"     INT,
    "candidacyId"    UUID,
    "votes"          BIGINT,
    PRIMARY KEY (("processId", "provinceId"), "candidacyId")
);

-- Q4: results of one candidacy across all polling stations
CREATE TABLE IF NOT EXISTS electoral_system."resultsByCandidacy" (
    "processId"      TEXT,
    "candidacyId"    UUID,
    "provinceId"     INT,
    "municipalityId" INT,
    "stationId"      TEXT,
    "votes"          BIGINT,
    PRIMARY KEY (
        ("processId", "candidacyId"),
        "provinceId",
        "municipalityId",
        "stationId"
    )
);

-- Q6: incremental scrutiny progress (one record per candidacy and batch)
-- totalVotes = votes cast in the station (unopened ballots)
-- votes      = cumulative votes of the candidacy up to this batch
CREATE TABLE IF NOT EXISTS electoral_system."records" (
    "processId"      TEXT,
    "provinceId"     INT,
    "municipalityId" INT,
    "stationId"      TEXT,
    "candidacyId"    UUID,
    "recordId"       UUID,
    "sequence"       INT,
    "scrutinyDate"   TIMESTAMP,
    "totalVotes"     BIGINT,
    "votes"          BIGINT,
    PRIMARY KEY (
        ("processId", "provinceId", "municipalityId"),
        "stationId",
        "sequence",
        "scrutinyDate",
        "candidacyId"
    )
);

-- Q5: electoral minutes received and their status
CREATE TABLE IF NOT EXISTS electoral_system."electoralMinutes" (
    "processId"      TEXT,
    "provinceId"     INT,
    "municipalityId" INT,
    "stationId"      TEXT,
    "minuteId"      UUID,
    "scrutinyDate"   TIMESTAMP,
    "receptionDate"  TIMESTAMP,
    "status"         TEXT,
    "documentHash"   TEXT,
    "version"        INT,
    PRIMARY KEY (
        ("processId", "provinceId", "municipalityId"),
        "stationId",
        "minuteId"
    )
);

-- Q7: incidents of one polling station
CREATE TABLE IF NOT EXISTS electoral_system."incidents" (
    "processId"      TEXT,
    "provinceId"     INT,
    "municipalityId" INT,
    "stationId"      TEXT,
    "incidentId"     UUID,
    "description"    TEXT,
    "date"           TIMESTAMP,
    "status"         TEXT,
    PRIMARY KEY (
        ("processId", "provinceId", "municipalityId"),
        "stationId",
        "incidentId"
    )
);

-- Blank and null vote totals (pseudo-candidacies), used by Q7
CREATE TABLE IF NOT EXISTS electoral_system."resultsByVoteType" (
    "processId"      TEXT,
    "type"           TEXT,   -- BLANK | NULL
    "votes"          BIGINT,
    "totalVotes"     BIGINT,
    "percentage"     DOUBLE,
    PRIMARY KEY (("processId"), "type")
);
