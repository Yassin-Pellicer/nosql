const d = db.getSiblingDB("draw_module");

d.createCollection("persons");
d.createCollection("draws");
d.createCollection("assignments");
d.createCollection("notifications");
d.createCollection("excuses");

d.persons.createIndex({ personId: 1 }, { unique: true });
d.persons.createIndex({ sectionId: 1 });

d.draws.createIndex({ drawId: 1 }, { unique: true });
d.draws.createIndex({ processId: 1 });
d.draws.createIndex({ stationId: 1 });

d.assignments.createIndex({ drawId: 1, role: 1, type: 1, order: 1 }, { unique: true });
d.assignments.createIndex({ personId: 1 });
d.assignments.createIndex({ stationId: 1, status: 1 });

d.notifications.createIndex({ assignmentId: 1 });
d.notifications.createIndex({ status: 1 });
d.excuses.createIndex({ assignmentId: 1 });
d.excuses.createIndex({ status: 1 });

print("Schema created. Collections:");
printjson(d.getCollectionNames());
