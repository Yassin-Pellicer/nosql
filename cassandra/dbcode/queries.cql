-- Example queries for the scrutiny module (keyspace: electoral_system).
-- Run against the cluster with: ./scripts/run-queries.sh

-- Q1. Full scrutiny trail of one polling station, grouped by batch and date.
--     For each candidacy it shows the running total (votes) and the station
--     total (totalVotes).
SELECT "municipalityName", "sequence", "scrutinyDate", "candidacyAcronym",
       "recordId", "totalVotes", "votes"
FROM electoral_system."Record"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46017
  AND "stationId" = 'GE-2026-29N460170001PS1'
ORDER BY "sequence" ASC, "scrutinyDate" ASC, "candidacyId" ASC
LIMIT 50;

-- Q2. Incidents registered in one polling station.
SELECT "municipalityName", "description", "date", "status"
FROM electoral_system."Incident"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46250
  AND "stationId" = 'GE-2026-29N462500002PS1';

-- Q3. Results of one candidacy by municipality in a province.
SELECT "candidacyAcronym", "municipalityName", SUM("votes") AS "votes"
FROM electoral_system."CANDIDACY_RECEIVES_VOTES_RECORD"
WHERE "processId" = 'GE-2026-29N'
  AND "candidacyId" = 9b433a1f-00a5-5051-8a4b-4b628ce85376
  AND "provinceId" = 46
GROUP BY "municipalityId"
ORDER BY "municipalityId" ASC;

-- Q4. Total result of the voting process per candidacy.
SELECT "candidacyAcronym", "votes", "totalVotes", "percentage"
FROM electoral_system."PROCESS_HAS_CANDIDACY_CANDIDACY"
WHERE "processId" = 'GE-2026-29N';

-- Q5. Results of one polling station: votes obtained by each candidacy.
SELECT "municipalityName", "candidacyAcronym", "votes", "scrutinyDate"
FROM electoral_system."STATION_HAS_RECORD_RECORD"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46017
  AND "stationId" = 'GE-2026-29N460170001PS1';

-- Q6. Candidacy catalogue for the electoral process.
SELECT "candidacyId", "acronym", "name", "type"
FROM electoral_system."Candidacy"
WHERE "processId" = 'GE-2026-29N';

-- Q7. Electoral minutes received from one polling station.
SELECT "municipalityId", "stationId", "minuteId", "scrutinyDate",
       "receptionDate", "status", "documentHash", "version"
FROM electoral_system."ElectoralMinute"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46017
  AND "stationId" = 'GE-2026-29N460170001PS1';
