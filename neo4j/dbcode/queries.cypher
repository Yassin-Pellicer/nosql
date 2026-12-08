// Example queries for the electoral domain (database: elections).
// Run against Neo4j with: ./scripts/run-queries.sh

// 1. People eligible for a polling station (18-70 years old) per municipality.
MATCH (e:ElectionProcess {processId: 'GE-2026-29N'})<-[:PARTICIPATES_IN]-(m:Municipality)
  -[:CONTAINS]->(:ElectoralSection)<-[:REGISTERED_IN]-(per:Person)
WHERE per.age >= 18 AND per.age <= 70
RETURN m.name AS municipality, count(per) AS eligible
ORDER BY eligible DESC
LIMIT 20;

// 2. Sections of a municipality (Alzira), with their registered people and
//    their polling stations.
MATCH (m:Municipality {name: 'Alzira'})-[:CONTAINS]->(s:ElectoralSection)
OPTIONAL MATCH (s)<-[:REGISTERED_IN]-(per:Person)
WITH s, count(per) AS people
OPTIONAL MATCH (s)-[:CONTAINS]->(ps:PollingStation)
RETURN s.sectionId AS section,
  people,
  collect(ps.stationId) AS stations
ORDER BY section;

// 3. People registered in a specific electoral section (by sectionId).
MATCH (p:Person)-[:REGISTERED_IN]->(s:ElectoralSection { sectionId: 'GE-2026-29N460170031' })
RETURN s.sectionId AS section,
  p.personId AS personId,
  p.name AS name,
  p.surname1 AS surname1,
  p.surname2 AS surname2,
  p.age AS age
ORDER BY p.surname1, p.surname2, p.name;

// 4. People registered in a province (València, id 46).
MATCH (person:Person)-[:REGISTERED_IN]->(s:ElectoralSection)
  <-[:CONTAINS]-(m:Municipality)-[:BELONGS_TO]->(prov:Province {provinceId: '46'})
RETURN s.sectionId AS section,
  person.personId AS personId,
  person.name AS name,
  person.surname1 AS surname1,
  person.surname2 AS surname2,
  person.age AS age
ORDER BY surname1, surname2, name;

// 5. Locate a person (Yassin Pellicer Lamla) and the municipality of their section.
MATCH (p:Person { name: 'Yassin', surname1: 'Pellicer', surname2: 'Lamla' })
  -[:REGISTERED_IN]->(s:ElectoralSection)<-[:CONTAINS]-(m:Municipality)
RETURN p.personId, p.age, s.sectionId, m.name;
