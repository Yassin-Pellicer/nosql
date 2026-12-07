// ============================================================
// Draw module schema (database: draw_module)
// Names follow the UML (English classes/fields):
//   Draw (draws), Assignment (assignments), Notification (notifications),
//   Excuse (excuses), Person (persons)
// Run without authentication:
//   docker exec -i mongo1 mongosh "mongodb://localhost:27017/draw_module?replicaSet=rsElectoral" --quiet < schema.js
// ============================================================

const d = db.getSiblingDB("draw_module");

// ---- Collections ----
d.createCollection("persons");        // Person
d.createCollection("draws");          // Draw
d.createCollection("assignments");    // Assignment
d.createCollection("notifications");  // Notification
d.createCollection("excuses");        // Excuse

// ---- Indexes ----
// Person: personal data of the census. Eligibility is resolved in Neo4j.
d.persons.createIndex({ personId: 1 }, { unique: true });
d.persons.createIndex({ sectionId: 1 });

// Draw: audit of the draw (RUNS ElectionProcess, one per station).
d.draws.createIndex({ drawId: 1 }, { unique: true });
d.draws.createIndex({ processId: 1 });
d.draws.createIndex({ stationId: 1 });

// Assignment: resulting assignments (GENERATES / RECEIVES / CORRESPONDS_TO).
// Unique per (draw, role, type, order) => no duplicated roles in a station.
d.assignments.createIndex({ drawId: 1, role: 1, type: 1, order: 1 }, { unique: true });
d.assignments.createIndex({ personId: 1 });
d.assignments.createIndex({ stationId: 1, status: 1 });

// Notification / Excuse: traceability (HAS_NOTIFICATION / HAS_EXCUSE).
d.notifications.createIndex({ assignmentId: 1 });
d.notifications.createIndex({ status: 1 });
d.excuses.createIndex({ assignmentId: 1 });
d.excuses.createIndex({ status: 1 });

print("Schema created. Collections:");
printjson(d.getCollectionNames());
