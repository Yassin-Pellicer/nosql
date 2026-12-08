# MongoDB — Clúster del módulo de sorteo (replica set de 6 nodos)

Base de datos NoSQL documental que almacena toda la información del **sorteo**:
`persons` (censo), `draws` (auditoría), `assignments`, `notifications` y
`excuses` (nombres alineados con el UML).

> Arquitectura: **replica set de 6 nodos** (5 con datos y voto + 1 oculto y
> retrasado), **sin autenticación** (entorno de laboratorio). Los 6 nodos viven
> como contenedores Docker con `network_mode: host`, cada uno en un puerto
> `localhost` distinto (27017–27022), accesibles directamente desde el host.

---

## 1. Arquitectura

| Nodo | Rol | `priority` | `hidden` | `secondaryDelaySecs` | Puerto |
|------|-----|-----------|----------|----------------------|--------|
| `mongo1` | Primario preferido | 3 | no | 0 | `localhost:27017` |
| `mongo2` | Secundario | 2 | no | 0 | `localhost:27018` |
| `mongo3` | Secundario | 2 | no | 0 | `localhost:27019` |
| `mongo4` | Secundario | 1 | no | 0 | `localhost:27020` |
| `mongo5` | Secundario | 1 | no | 0 | `localhost:27021` |
| `mongo6` | Oculto + retrasado | 0 | sí | 3600 s | `localhost:27022` |

- Replica set `rsElectoral`, base de datos `draw_module`.
- **6 votantes → mayoría 4 → tolera 2 caídas**.

---

## 2. Requisitos previos

- Docker + Docker Compose (`sudo apt install docker-compose-plugin`).
- Imagen oficial `mongo:7.0` (se descarga sola).
- Para `draw/draw.py`: Python 3 y `pip install neo4j pymongo`.

> Los comandos `mongosh` se ejecutan **dentro del contenedor** con
> `docker exec mongo1 mongosh ...`; no hace falta instalar `mongosh` en el host.

---

## 3. Ficheros

```
mongodb/
├── MONGODB.md          # este documento
├── docker-compose.yml  # 6 nodos mongo1..mongo6 (network_mode: host)
├── scripts/
│   ├── init-cluster.sh # rs.initiate (sin auth)
│   └── run-queries.sh  # ejecuta dbcode/queries.js
├── dbcode/
│   ├── schema.js       # colecciones e índices
│   └── queries.js      # consultas de ejemplo
└── draw/
    ├── draw.py         # sistema de sorteo end-to-end (Neo4j -> MongoDB)
    └── eligibles.json  # censo elegible intermedio
```

---

## 4. Puesta en marcha

```bash
cd mongodb
docker compose up -d          # 1. levantar los 6 nodos
./scripts/init-cluster.sh     # 2. iniciar el replica set (espera primario)
```

### 4.1 Cargar el esquema

```bash
docker exec -i mongo1 mongosh \
  "mongodb://localhost:27017/draw_module?replicaSet=rsElectoral" \
  --quiet < dbcode/schema.js
```

### 4.2 Ejecutar el sorteo

```bash
pip install neo4j pymongo   # primera vez
python3 draw/draw.py
```

`draw/draw.py` ejecuta las 5 fases y persiste cada una:

1. **Eligible**: lee de Neo4j los mayores de edad (con su sección), los guarda
   en `draw/eligibles.json` y los sincroniza en MongoDB `persons`.
2. **Draw (por mesa)**: para **cada** mesa (polling station) elige a sus 9
   miembros entre los elegibles de su sección, de forma determinista
   (seed + hashes) y escribe un `draws` por mesa. Las mesas de una misma
   sección comparten un pool disjunto, así que **ninguna persona se designa en
   dos mesas**. La generación de Neo4j crea 1, 2 o 3 mesas por sección según su
   población elegible (menos de 18 → 1; menos de 27 → 2; si no, 3), de modo que
   siempre hay gente suficiente en la propia sección.
3. **Assignments**: asigna 9 cargos por mesa (3 titulares + 6 suplentes) y
   escribe `assignments`.
4. **Notifications**: escribe una por assignment en `notifications`.
5. **Excuses**: escribe excusas simuladas (5% de los titulares y 1% de los
   suplentes) en `excuses`.

### 4.3 Ejecutar las consultas

```bash
./scripts/run-queries.sh                  # ejecuta dbcode/queries.js
./scripts/run-queries.sh dbcode/otro.js   # ejecuta otro fichero
```

---

## 5. Verificación

```bash
docker exec mongo1 mongosh \
  "mongodb://localhost:27017/draw_module?replicaSet=rsElectoral" \
  --quiet --eval 'rs.status().members.map(m=>({n:m.name,s:m.stateStr}))'
```

Debe haber **1 PRIMARY** (`localhost:27017`) y **5 SECONDARY**.

---

## 6. Modelo de datos (colecciones)

Colecciones y campos alineados con el **UML** (inglés):

| Colección | Clase UML | Campos |
|-----------|-----------|--------|
| `persons` | Person | `personId`, `name`, `surname1`, `surname2`, `age`, `sectionId` |
| `draws` | Draw | `drawId`, `processId`, `stationId`, `executionDate`, `algorithm`, `seed`, `populationHash`, `resultHash`, `status` |
| `assignments` | Assignment | `assignmentId`, `drawId`, `personId`, `stationId`, `role`, `type`, `order`, `status` |
| `notifications` | Notification | `notificationId`, `assignmentId`, `sendDate`, `status` |
| `excuses` | Excuse | `excuseId`, `assignmentId`, `reason`, `requestDate`, `status` |

**Enumeraciones (UML):**
- `role` ∈ `PRESIDENT`, `MEMBER_1`, `MEMBER_2` (`StationRole`).
- `type` ∈ `PRIMARY`, `SUBSTITUTE` (`AssignmentType`).

**Relaciones (UML) y cómo se materializan en MongoDB:**

| Relación UML | Implementación |
|--------------|----------------|
| `ElectionProcess` –RUNS→ `Draw` | `draws.processId` |
| `Draw` –GENERATES→ `Assignment` | `assignments.drawId` |
| `Person` –RECEIVES→ `Assignment` | `assignments.personId` |
| `PollingStation` –CORRESPONDS_TO→ `Assignment` | `assignments.stationId` |
| `Assignment` –HAS_NOTIFICATION→ `Notification` | `notifications.assignmentId` |
| `Assignment` –HAS_EXCUSE→ `Excuse` | `excuses.assignmentId` |

Índices clave (ver `dbcode/schema.js`): único `drawId` en `draws`; **único**
`(drawId, role, type, order)` en `assignments` (evita cargos duplicados por mesa).

---

## 7. Tolerancia a fallos

Con 6 votantes y mayoría 4, **tolera 2 caídas**:

```bash
docker stop mongo1          # cae el primario -> se elige otro (mongo2)
docker exec mongo1 mongosh --port 27018 --quiet --eval 'db.hello().isWritablePrimary'
docker start mongo1         # se reincorpora como secundario
```

| Fallos | Estado |
|--------|--------|
| 0–2 nodos | OK (failover si cae el primario) |
| 3 nodos | Sin mayoría: solo lecturas, sin escrituras |

---

## 8. Comandos útiles

```bash
docker compose up -d        # arrancar
docker compose down         # parar (conserva datos)
docker compose down -v      # parar Y borrar datos (¡destructivo!)
docker compose ps           # estado de los 6 nodos
docker logs -f mongo1       # logs
docker exec -it mongo1 mongosh --port 27017   # shell interactivo
```

> Nota: al usar `network_mode: host`, los puertos ya son los del host
> (`localhost:27017..27022`), así que no hace falta mapear puertos ni editar
> `/etc/hosts`.
