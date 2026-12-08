const d = db.getSiblingDB("draw_module");

const STATION =
  (d.draws.findOne({}, { stationId: 1 }) || {}).stationId || "GE-2026-29N460170001PS1";
const PROCESS =
  (d.draws.findOne({}, { processId: 1 }) || {}).processId || "GE-2026-29N";

// ------------------------------------------------------------
// 1. Composición de una mesa: titulares y suplentes con nombre
// ------------------------------------------------------------
print(`\n== 1. Composición de la mesa ${STATION} ==`);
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
        nombre: {
          $concat: [
            "$person.name",
            " ",
            "$person.surname1",
            " ",
            "$person.surname2",
          ],
        },
      },
    },
  ])
  .forEach(printjson);

// ------------------------------------------------------------
// 2. Sorteos de un proceso electoral con sus datos de auditoría
// ------------------------------------------------------------
print(`\n== 2. Sorteos del proceso ${PROCESS} (primeros 10) ==`);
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

// ------------------------------------------------------------
// 3. Excusas pendientes con la persona y la mesa afectadas
// ------------------------------------------------------------
print("\n== 3. Excusas pendientes (últimas 10) ==");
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
        nombre: {
          $concat: ["$person.name", " ", "$person.surname1"],
        },
      },
    },
  ])
  .forEach(printjson);

// ------------------------------------------------------------
// 4. Tipos de excusas: recuento por motivo, con cuántas siguen
//    pendientes y su porcentaje sobre el total de excusas.
// ------------------------------------------------------------
print("\n== 4. Excusas por tipo (motivo) ==");
const totalExcusas = d.excuses.countDocuments();
const porTipo = d.excuses
  .aggregate([
    {
      $group: {
        _id: "$reason",
        total: { $sum: 1 },
        pendientes: {
          $sum: { $cond: [{ $eq: ["$status", "PENDING"] }, 1, 0] },
        },
      },
    },
    { $sort: { total: -1, _id: 1 } },
    {
      $project: {
        _id: 0,
        motivo: "$_id",
        total: 1,
        pendientes: 1,
        porcentaje: {
          $round: [
            {
              $multiply: [
                { $divide: ["$total", Math.max(totalExcusas, 1)] },
                100,
              ],
            },
            2,
          ],
        },
      },
    },
  ])
  .toArray();

print(`Total de excusas: ${totalExcusas}`);
for (const tipo of porTipo) printjson(tipo);
