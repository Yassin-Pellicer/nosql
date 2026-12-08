SELECT "sequence", "scrutinyDate", "candidacyId", "recordId",
       "totalVotes", "votes"
FROM electoral_system."records"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46017
  AND "stationId" = 'GE-2026-29N460170001PS1'
ORDER BY "sequence" ASC, "scrutinyDate" ASC, "candidacyId" ASC
LIMIT 50;


SELECT "stationId",
       MAX("sequence")     AS "lastBatch",
       MAX("scrutinyDate") AS "lastUpdate"
FROM electoral_system."records"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46017
GROUP BY "stationId";


SELECT "municipalityId", SUM("votes") AS "totalVotes"
FROM electoral_system."resultsByCandidacy"
WHERE "processId" = 'GE-2026-29N'
  AND "candidacyId" = 9b433a1f-00a5-5051-8a4b-4b628ce85376
  AND "provinceId" = 46
GROUP BY "municipalityId";


SELECT "stationId", "status", "receptionDate", "documentHash", "version"
FROM electoral_system."electoralMinutes"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 21
  AND "municipalityId" = 21050
  AND "status" = 'RECEIVED'
ALLOW FILTERING;


SELECT "stationId", "description", "date", "status"
FROM electoral_system."incidents"
WHERE "processId" = 'GE-2026-29N'
  AND "provinceId" = 46
  AND "municipalityId" = 46250
  AND "date" >= '2026-11-29 21:00:00+0000'
ALLOW FILTERING;


SELECT "candidacyId", SUM("votes") AS "totalVotes", COUNT(*) AS "stations"
  FROM electoral_system."resultsByCandidacy"
  WHERE "processId" = 'GE-2026-29N'
  GROUP BY "candidacyId"
ALLOW FILTERING;


SELECT "type" AS "voteType",
       "votes" AS "quantity",
       "totalVotes",
       "percentage"
  FROM electoral_system."resultsByVoteType"
 WHERE "processId" = 'GE-2026-29N';
