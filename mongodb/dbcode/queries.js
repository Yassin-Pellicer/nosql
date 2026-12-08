// Example queries for the draw module (database: draw_module).
// Run against the replica set with: ./scripts/run-queries.sh

const d = db.getSiblingDB("draw_module");

// Pick an arbitrary station/process from the data as a demo target.
const STATION =
  (d.draws.findOne({}, { stationId: 1 }) || {}).stationId || "GE-2026-29N460170001PS1";
const PROCESS =
  (d.draws.findOne({}, { processId: 1 }) || {}).processId || "GE-2026-29N";

// 1. Composition of a polling station: titulars and substitutes with their names.
print(`\n== 1. Station ${STATION} composition ==`);
d.assignments
  .aggregate([
    { $match: { stationId: STATION } },
    { $sort: { type: 1, role: 1, order: 1 } },
    {
      $lookup: {
        from: "persons",
        localField: "personId",
        foreignField: "personId",
        as: "person",
      },
    },
    { $unwind: "$person" },
    {
      $project: {
        _id: 0,
        role: 1,
        type: 1,
        order: 1,
        status: 1,
        personId: 1,
        name: {
          $concat: ["$person.name", " ", "$person.surname1", " ", "$person.surname2"],
        },
      },
    },
  ])
  .forEach(printjson);

// 2. Draws of a process with their audit data (seed and hashes), first 10.
print(`\n== 2. Draws of process ${PROCESS} (first 10) ==`);
d.draws
  .find(
    { processId: PROCESS },
    {
      _id: 0,
      drawId: 1,
      stationId: 1,
      executionDate: 1,
      seed: 1,
      populationHash: 1,
      resultHash: 1,
      status: 1,
    }
  )
  .sort({ stationId: 1 })
  .limit(10)
  .forEach(printjson);

// 3. Pending excuses with the person and station affected, last 10.
print("\n== 3. Pending excuses (last 10) ==");
d.excuses
  .aggregate([
    { $match: { status: "PENDING" } },
    { $sort: { requestDate: -1 } },
    { $limit: 10 },
    {
      $lookup: {
        from: "assignments",
        localField: "assignmentId",
        foreignField: "assignmentId",
        as: "assignment",
      },
    },
    { $unwind: "$assignment" },
    {
      $lookup: {
        from: "persons",
        localField: "assignment.personId",
        foreignField: "personId",
        as: "person",
      },
    },
    { $unwind: "$person" },
    {
      $project: {
        _id: 0,
        excuseId: 1,
        reason: 1,
        requestDate: 1,
        stationId: "$assignment.stationId",
        role: "$assignment.role",
        type: "$assignment.type",
        personId: "$assignment.personId",
        name: { $concat: ["$person.name", " ", "$person.surname1"] },
      },
    },
  ])
  .forEach(printjson);

// 4. Excuses grouped by reason, with how many are still pending and their
//    percentage of the total number of excuses.
print("\n== 4. Excuses by reason ==");
const totalExcuses = d.excuses.countDocuments();
const byReason = d.excuses
  .aggregate([
    {
      $group: {
        _id: "$reason",
        total: { $sum: 1 },
        pending: { $sum: { $cond: [{ $eq: ["$status", "PENDING"] }, 1, 0] } },
      },
    },
    { $sort: { total: -1, _id: 1 } },
    {
      $project: {
        _id: 0,
        reason: "$_id",
        total: 1,
        pending: 1,
        percentage: {
          $round: [{ $multiply: [{ $divide: ["$total", Math.max(totalExcuses, 1)] }, 100] }, 2],
        },
      },
    },
  ])
  .toArray();

print(`Total excuses: ${totalExcuses}`);
for (const row of byReason) printjson(row);
