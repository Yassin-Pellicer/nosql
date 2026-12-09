CREATE KEYSPACE IF NOT EXISTS electoral_system
WITH replication = {
    'class': 'NetworkTopologyStrategy',
    'datacenter1': 6
};

CREATE TABLE IF NOT EXISTS electoral_system."Candidacy" (
    "processId"      TEXT,
    "candidacyId"    UUID,
    "name"           TEXT,
    "acronym"        TEXT,
    "type"           TEXT,
    PRIMARY KEY (("processId"), "candidacyId")
);

CREATE TABLE IF NOT EXISTS electoral_system."StationResult" (
    "processId"        TEXT,
    "provinceId"       INT,
    "municipalityId"   INT,
    "municipalityName" TEXT,
    "stationId"        TEXT,
    "candidacyId"      UUID,
    "candidacyName"    TEXT,
    "candidacyAcronym" TEXT,
    "votes"            BIGINT,
    "scrutinyDate"     TIMESTAMP,
    PRIMARY KEY (
        ("processId", "provinceId", "municipalityId"),
        "stationId",
        "candidacyId"
    )
);

CREATE TABLE IF NOT EXISTS electoral_system."CandidacyResult" (
    "processId"        TEXT,
    "candidacyId"      UUID,
    "candidacyName"    TEXT,
    "candidacyAcronym" TEXT,
    "provinceId"       INT,
    "municipalityId"   INT,
    "municipalityName" TEXT,
    "stationId"        TEXT,
    "votes"            BIGINT,
    PRIMARY KEY (
        ("processId", "candidacyId"),
        "provinceId",
        "municipalityId",
        "stationId"
    )
);

CREATE TABLE IF NOT EXISTS electoral_system."ProcessResult" (
    "processId"        TEXT,
    "candidacyId"      UUID,
    "candidacyName"    TEXT,
    "candidacyAcronym" TEXT,
    "votes"            BIGINT,
    "totalVotes"       BIGINT,
    "percentage"       DOUBLE,
    PRIMARY KEY (("processId"), "candidacyId")
);

CREATE TABLE IF NOT EXISTS electoral_system."Record" (
    "processId"        TEXT,
    "provinceId"       INT,
    "municipalityId"   INT,
    "municipalityName" TEXT,
    "stationId"        TEXT,
    "candidacyId"      UUID,
    "candidacyName"    TEXT,
    "candidacyAcronym" TEXT,
    "recordId"         UUID,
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

CREATE TABLE IF NOT EXISTS electoral_system."ElectoralMinute" (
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

CREATE TABLE IF NOT EXISTS electoral_system."Incident" (
    "processId"        TEXT,
    "provinceId"       INT,
    "municipalityId"   INT,
    "municipalityName" TEXT,
    "stationId"        TEXT,
    "incidentId"       UUID,
    "description"    TEXT,
    "date"           TIMESTAMP,
    "status"         TEXT,
    PRIMARY KEY (
        ("processId", "provinceId", "municipalityId"),
        "stationId",
        "incidentId"
    )
);

