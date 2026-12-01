# port-polyglot-capstone v2
Advanced Databases capstone: port logistics and reefer containers (PostgreSQL + Neo4j)

# Port Logistics & Reefer Containers — Polyglot Persistence Capstone

**Course:** Advanced Databases (UEF11) · Université Constantine 2 · 2026/2027
**Team:** 3 members · **Stack:** PostgreSQL (object-relational core) + Neo4j (traceability graph) + EXPLAIN ANALYZE tuning · 

---

## 1. The idea in one paragraph

A seaport (think **Djen Djen**, **Skikda**, **Alger**) handles thousands of containers a day. **Reefer** containers carry frozen meat, medicines and fruit and must stay at their target temperature (e.g. −18 °C). Two very different workloads live in this system:

| Workload | Nature | Best engine |
|---|---|---|
| Ports, ships, captains, owners, containers, berth bookings, fees, customs inspections | Strong constraints, transactions, concurrency, security | **PostgreSQL** |
| "Where has this container been? Who carried it? Which other containers visited the same ports?" | Multi-hop relationship traversal | **Neo4j** |

PostgreSQL is the **backbone** (component A). Neo4j takes **one slice of the same domain** — the transit history (component B). We then **tune PostgreSQL** with indexes and measure it (component C).

> **One system, one domain.** The Neo4j graph is *derived from* the PostgreSQL data (export → CSV → `LOAD CSV`). We never invent a second dataset.

### Deliverables
- [ ] Code rebuilds cleanly from `docker compose down -v` → `up`, with a README
- Slides (10–15) · Oral defense with live demo
- [ ] Bonus: Citus distribution
### Final table list (11 tables + 3 child tables)

---

## 2. Tools to install (each member)

| Tool | Why | Notes |
|---|---|---|
| **Git** | version control | https://git-scm.com |
| **GitHub account** | shared repo | all 3 members |
| **Docker Desktop** | the standard course lab | Needs virtualization ON + WSL2 on Windows |
| **VS Code** | editor | extensions: *SQL*, *Docker*, *GitLens*, *Markdown Preview* |
| **DBeaver** or **pgAdmin** *(optional)* | visual SQL client | psql inside the container is enough |
| **Neo4j Browser** | runs inside the Neo4j container, nothing to install | usually http://localhost:7474 |
| **Python 3.11+** *(optional)* | only if you generate data with scripts / Faker | `pip install faker pandas` |
| **dbdiagram.io** or **draw.io** | ER diagram for the report | free, in the browser |
| **Word / Google Docs + PowerPoint / Canva** | report and slides | |


### 3 Everyone clones
```bash
git config --global user.name  "Your Name"
git config --global user.email "you@example.com"

git clone https://github.com/<owner>/port-polyglot-capstone.git
cd port-polyglot-capstone
```

### 3.2 Folder structure 
```
port-polyglot-capstone/
├── README.md
├── docker-compose.yml          # copy of the standard course lab (do NOT change versions)
├── .env.example                # passwords/ports (real .env is git-ignored)
├── .gitignore
├── postgres/
│   └── initdb/                 # runs ONLY on an empty volume, in filename order
│       ├── 01_schema.sql           # schemas, types, tables, constraints, inheritance
│       ├── 02_reference_seed.sql   # hand-written ports, owners, captains, ships
│       ├── 03_functions_triggers.sql
│       ├── 04_procedures.sql       # reserver_quai, etc.
│       ├── 05_views.sql            # views + materialized views
│       ├── 06_security.sql         # roles, GRANT/REVOKE, RLS
│       └── 07_volume_seed.sql      # generate_series data (component C data)
├── performance/
│   ├── 01_queries_before.sql
│   ├── 02_indexes.sql
│   ├── 03_queries_after.sql
│   └── results.md              # before/after table + trade-off
├── neo4j/
│   ├── export_from_postgres.sql    # \copy ... TO CSV
│   ├── 01_constraints.cypher
│   ├── 02_load.cypher              # LOAD CSV
│   ├── 03_queries.cypher           # the 5+ queries
│   └── JUSTIFICATION.md            # half-page
├── citus/                      # bonus
├── tests/
│   └── concurrency_demo.md     # the two-terminal booking demo, step by step
├── docs/
│   ├── er-diagram.png
│   ├── report/                 # report draft
│   └── slides/
└── scripts/
    ├── rebuild.sh              # down -v, up, wait, load graph
    └── rebuild.ps1             # same for Windows PowerShell
```

## Run the PostgreSQL-to-Neo4j demo

The sample port names refer to real locations, but their capacities and coordinates are illustrative. Vessels, owners, containers, and missions are fictional demonstration records. The mission tables provide the route history used to build the Neo4j graph.

Start PostgreSQL and Neo4j:

```powershell
docker compose --profile sql --profile graph up -d
```

On a new database, the SQL files in `postgres/initdb` run automatically. For an existing database, apply the migration, then create the roles and sample records:

```powershell
docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d advdb -f /docker-entrypoint-initdb.d/02_mission_schema.sql
docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d advdb -f /workspace/scripts/02_roles.sql
docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d advdb -f /workspace/scripts/generate_data.sql
```

Export the PostgreSQL records to the shared `neo4j/import` folder, then create graph constraints and import the CSV files:

```powershell
docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d advdb -f /workspace/scripts/export_neo4j.sql
docker compose exec -T neo4j cypher-shell -u neo4j -p studentpw -f /var/lib/neo4j/import/01_constraints.cypher
docker compose exec -T neo4j cypher-shell -u neo4j -p studentpw -f /var/lib/neo4j/import/import_to_neo4j.cypher
```

Open [Neo4j Browser](http://localhost:7474) and run `MATCH (c:Conteneur)-[:A_VISITE]->(p:Port) RETURN c.code_iso, p.nom`. The scripts use `MERGE`/conflict handling so the role and sample-data commands can be rerun safely.

The roles are non-login permission groups. For a local permissions demo, connect as `student` and use `SET ROLE admin_port`, `SET ROLE agent_douane`, or `SET ROLE logisticien`. Do not use the example passwords outside this local exercise.


### 3.4 Daily Git workflow (everyone)
```bash
git checkout main && git pull                 # start fresh
git checkout -b feat/a-schema                 # one branch per task
# ... work ...
git add postgres/initdb/01_schema.sql
git commit -m "A: add port, quai, conteneur tables with constraints"
git push -u origin feat/a-schema
```:Mission)-[:A_UTILISE]->(n:Navire)

# Parts A + B: how to run

Put the `part_ab` folder next to `docker-compose.yml` (port-polyglot-capstone/part_ab).
It does not overwrite your existing files.

## Run (PowerShell, Docker Desktop started)
    cd "C:\Users\ZY LAPTOP\Desktop\port_polyglot_capston\port-polyglot-capstone"
    powershell -ExecutionPolicy Bypass -File .\part_ab\run_a_b.ps1

The script drops and recreates only the database `port_capstone`, then loads Neo4j.
Assumptions: compose services are named `postgres` and `neo4j`; Neo4j login comes from NEO4J_AUTH.

## Show Part A
    docker compose cp part_ab postgres:/tmp/part_ab
    docker compose exec postgres sh -c 'psql -U ${POSTGRES_USER:-postgres} -d port_capstone -f /tmp/part_ab/partA/06_tests.sql'
The ERROR lines announced in the output are intentional (they prove the protections work).

## Concurrency demo (two terminals)
Open psql in both:
    docker compose exec postgres sh -c 'psql -U ${POSTGRES_USER:-postgres} -d port_capstone'

    -- Terminal 1
    BEGIN;
    CALL reserver_quai(1, 1, '2027-01-01', '2027-01-02');
    -- Terminal 2 (blocks)
    CALL reserver_quai(1, 2, '2027-01-01', '2027-01-02');
    -- Terminal 1
    COMMIT;
    -- Terminal 2 now shows: ERROR: Quai 1 deja reserve sur ce creneau
Before repeating: DELETE FROM reservation_quai WHERE date_debut >= '2027-01-01';

## Show Part B
Open http://localhost:7474 (if that port is mapped), then paste the lines of
`partB/04_queries.cypher` (run the three :param lines first).

## Clean rebuild
    docker compose --profile sql --profile graph down -v    # WIPES all data of these lab services
    powershell -ExecutionPolicy Bypass -File .\part_ab\run_a_b.ps1

## Expected counts
PostgreSQL: 2000 conteneurs, 1000 missions, 7998 conteneur_mission.
Neo4j nodes: Conteneur 2000, Mission 1000, Navire 60, Port 12, Proprietaire 20.
Relationships: A_TRANSPORTE 7998, A_VISITE 15996, APPARTIENT_A 2000,
A_UTILISE / A_PARTI_DE / A_ARRIVE_A 1000 each.

## Tested / not tested
- Part A SQL, CSV export, concurrency demo: run on PostgreSQL 18.3.
- Cypher: syntax checked only, never executed on a Neo4j server.
- run_a_b.ps1 and your docker-compose.yml: not run.

## Not included yet (Part C)
The Q1, Q2 and Q3 indexes are deliberately absent: measure with EXPLAIN (ANALYZE, BUFFERS) first.
