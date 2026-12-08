-- Example queries for the scrutiny module (keyspace: electoral_system).
-- Run against the cluster with: ./scripts/run-queries.sh
-- NOTE: ALLOW FILTERING is used on non-key columns (status, date) on purpose.

-- Q1. Full scrutiny trail of one polling station, grouped by batch and date.
--     For each candidacy it shows the running total (votes) and the station
--     total (totalVotes).
SELECT "sequence", "scrutinyDate", "candidacyId", "recordId",
       "totalVotes", "votes"
FROM electoral_system."Record"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46017
  AND "stationId" = 'GE-2026-29N460170001PS1'
ORDER BY "sequence" ASC, "scrutinyDate" ASC, "candidacyId" ASC
LIMIT 50;

-- Q2. Scrutiny progress of every station in a municipality: last batch and
--     last update time of each station.
SELECT "stationId",
       MAX("sequence")     AS "lastBatch",
       MAX("scrutinyDate") AS "lastUpdate"
FROM electoral_system."Record"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46017
GROUP BY "stationId";

-- Q3. Votes of one candidacy broken down by municipality in a province.
SELECT "municipalityId", SUM("votes") AS "totalVotes"
FROM electoral_system."CandidacyResult"
WHERE "processId" = 'GE-2026-29N'
  AND "candidacyId" = 9b433a1f-00a5-5051-8a4b-4b628ce85376
  AND "provinceId" = 46
GROUP BY "municipalityId";

-- Q4. Electoral minutes received but not computed yet, with their reception
--     time and document hash for integrity checking.
SELECT "stationId", "status", "receptionDate", "documentHash", "version"
FROM electoral_system."ElectoralMinute"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 21
  AND "municipalityId" = 21050
  AND "status" = 'RECEIVED'
ALLOW FILTERING;

-- Q5. Incidents registered after 21:00 in a municipality.
SELECT "stationId", "description", "date", "status"
FROM electoral_system."Incident"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46250
  AND "date" >= '2026-11-29 21:00:00+0000'
ALLOW FILTERING;

-- Q6. Audit of all results per party: total votes and number of stations where
--     each candidacy received votes.
SELECT "candidacyId", SUM("votes") AS "totalVotes", COUNT(*) AS "stations"
  FROM electoral_system."CandidacyResult"
  WHERE "processId" = 'GE-2026-29N'
  GROUP BY "candidacyId"
ALLOW FILTERING;

-- Q7. Quantity and percentage of blank and null votes (precomputed summary).
SELECT "type" AS "voteType",
       "votes" AS "quantity",
       "totalVotes",
       "percentage"
  FROM electoral_system."VoteTypeResult"
 WHERE "processId" = 'GE-2026-29N';
