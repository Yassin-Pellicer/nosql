-- ============================================================
-- Scrutiny module — 5 example queries (Cassandra / electoral_system)
--
-- Sample identifiers used below:
--   processId = 'GE-2026-29N'
--   PP        = 9b433a1f-00a5-5051-8a4b-4b628ce85376
--
-- Run with:
--   cqlsh <ip-node-cassandra> 9042 -f queries.cql
--
-- NOTE: ALLOW FILTERING is used on purpose on non-key columns (status, date).
-- In production these filters should be modelled as their own tables.
-- ============================================================


-- ------------------------------------------------------------------
-- Q1. Full scrutiny trail of one polling station, grouped by batch.
-- Rows are grouped by `sequence` and then by `scrutinyDate`; for each
-- candidacy it shows the running total (votes) and the station total
-- (totalVotes).
-- ------------------------------------------------------------------
SELECT "sequence", "scrutinyDate", "candidacyId", "recordId",
       "totalVotes", "votes"
FROM electoral_system."records"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46017
  AND "stationId" = 'GE-2026-29N460170001PS1'
ORDER BY "sequence" ASC, "scrutinyDate" ASC, "candidacyId" ASC
LIMIT 50;


-- ------------------------------------------------------------------
-- Q2. Scrutiny progress of every polling station in a municipality.
-- Returns the last batch number and the last update time of each table,
-- i.e. how far the count has advanced (useful for live dashboards).
-- ------------------------------------------------------------------
SELECT "stationId",
       MAX("sequence")     AS "lastBatch",
       MAX("scrutinyDate") AS "lastUpdate"
FROM electoral_system."records"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46017
GROUP BY "stationId";


-- ------------------------------------------------------------------
-- Q3. Votes of one candidacy broken down by municipality in a province.
-- Uses the candidacy partition and aggregates the stations per
-- municipality (SUM of votes).
-- ------------------------------------------------------------------
SELECT "municipalityId", SUM("votes") AS "totalVotes"
FROM electoral_system."resultsByCandidacy"
WHERE "processId" = 'GE-2026-29N'
  AND "candidacyId" = 9b433a1f-00a5-5051-8a4b-4b628ce85376
  AND "provinceId" = 46
GROUP BY "municipalityId";


-- ------------------------------------------------------------------
-- Q4. Electoral minutes that have arrived but are not computed yet.
-- Operational query: which tables still need to be processed, with the
-- reception time and the document hash for integrity checking.
-- ------------------------------------------------------------------
SELECT "stationId", "status", "receptionDate", "documentHash", "version"
FROM electoral_system."electoralMinutes"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 21
  AND "municipalityId" = 21050
  AND "status" = 'RECEIVED'
ALLOW FILTERING;


-- ------------------------------------------------------------------
-- Q5. Incidents registered after 21:00 in a municipality.
-- Filters the incident partition by date to isolate the events
-- that may affect the final count.
-- ------------------------------------------------------------------
SELECT "stationId", "description", "date", "status"
FROM electoral_system."incidents"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46250
  AND "date" >= '2026-11-29 21:00:00+0000'
ALLOW FILTERING;

-- ------------------------------------------------------------------
-- Q6. Audit of all results per party.
-- Total votes and number of stations in which each candidacy received
-- votes, from the canonical per-candidacy table. This is the query used
-- to reconcile a party's result across the whole process.
-- ------------------------------------------------------------------
SELECT "candidacyId", SUM("votes") AS "totalVotes", COUNT(*) AS "stations"
  FROM electoral_system."resultsByCandidacy"
  WHERE "processId" = 'GE-2026-29N'
  GROUP BY "candidacyId"
ALLOW FILTERING;

-- ------------------------------------------------------------------
-- Q7. Quantity and percentage of blank and null votes.
-- Reads the precomputed per-process summary, one row per pseudo-
-- candidacy type (BLANK and NULL). `percentage` is relative to all
-- votes cast in the process.
-- ------------------------------------------------------------------
SELECT "type" AS "voteType",
       "votes" AS "quantity",
       "totalVotes",
       "percentage"
  FROM electoral_system."resultsByVoteType"
 WHERE "processId" = 'GE-2026-29N';
