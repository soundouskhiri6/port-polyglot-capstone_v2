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
- [x] Code rebuilds cleanly from `docker compose down -v` → `up`, with a README
- [x] Component A: PostgreSQL schema, procedures, triggers, views, security and tests
- [x] Component B: PostgreSQL-to-Neo4j export and graph queries
- [x] Component C: PostgreSQL indexing measurements and Citus bonus
- Slides (10–15) · Oral defense with live demo
- [x] Bonus: Citus mono-node/distributed comparison
### Final table list (11 tables + 3 child tables)

### Current implementation status

| Component | Status | Main files |
|---|---|---|
| A — PostgreSQL | Implemented and tested | `postgres_neo4j/partA/`, `postgres/initdb/10_port_capstone.sh` |
| B — Neo4j polyglot persistence | Implemented and tested | `neo4j/import/`, `scripts/export_neo4j.sql` |
| C — SQL tuning | Implemented | `performance/01_queries_before.sql`, `performance/02_indexes.sql`, `performance/03_queries_after.sql` |
| Citus bonus | Implemented | `citus/`, `docker-compose.yml` |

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
├── citus/
│   ├── 02_prepare_single_node.sql
│   ├── 03_prepare_distributed.sql
│   ├── 04_query_single_node.sql
│   └── 05_query_distributed.sql
├── neo4j/
│   ├── export_from_postgres.sql    # \copy ... TO CSV
│   ├── 01_constraints.cypher
│   ├── 02_load.cypher              # LOAD CSV
│   ├── 03_queries.cypher           # the 5+ queries
│   └── JUSTIFICATION.md            # half-page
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

From the repository root, with Docker Desktop running, start and build both components:

```powershell
powershell -ExecutionPolicy Bypass -File .\postgres_neo4j\run_a_b.ps1
```

The script starts PostgreSQL and Neo4j, rebuilds only the `port_capstone` database, applies the schema, views, roles and seed data, runs the SQL tests, exports CSV files, and loads the Neo4j graph. On the first start with an empty PostgreSQL volume, `postgres/initdb/10_port_capstone.sh` also initializes the database and runs the same tests.

To remove all data in the PostgreSQL and Neo4j volumes before a clean rebuild, run this destructive command from the repository root, then run the PowerShell script above:

```powershell
docker compose --profile sql --profile graph down -v
```

The SQL test script checks `v_manifeste`, refreshes `mv_frais_par_port` and compares its total with the source table. It also uses `SET ROLE` to verify the agent and logistics permissions, owner-level row security, and denied access. To rerun it manually:

```powershell
docker compose --profile sql --profile graph exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /postgres_neo4j/partA/06_tests.sql
```

The roles are non-login permission groups. In a local `psql` session connected as `student`, try `SET ROLE armateur_atlas; SELECT DISTINCT id_proprietaire FROM conteneur;` to see row-level filtering, or `SET ROLE armateur_atlas; SELECT * FROM mission;` to verify access is denied. Use `RESET ROLE` between examples. The demo credentials in `docker-compose.yml` are for local coursework only.

## Part C: PostgreSQL indexing and Citus

### 1. Build and load the measurement data

Start PostgreSQL and load Components A and B:

```powershell
powershell -ExecutionPolicy Bypass -File .\postgres_neo4j\run_a_b.ps1
```

Generate the benchmark volume once. The script adds 80,000 containers, 40,000 missions and 80,000 manifest associations:

```powershell
docker compose --profile sql exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /workspace/scripts/generate_data.sql
docker compose --profile sql cp .\performance postgres:/tmp/performance
```

### 2. Compare plans before and after indexing

Measure the four queries without the Part C indexes:

```powershell
docker compose --profile sql exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /tmp/performance/01_queries_before.sql
```

Create the indexes, update statistics, and rerun the exact same queries:

```powershell
docker compose --profile sql exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /tmp/performance/02_indexes.sql
docker compose --profile sql exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /tmp/performance/03_queries_after.sql
```

The benchmark covers:

| Query | Workload | Added index |
|---|---|---|
| Q1 | Reefer containers at port in a target-temperature range | Partial covering B-tree index |
| Q2 | Finished missions arriving at a port during a date range | Composite covering B-tree index |
| Q3 | Container manifest for the latest mission | Composite B-tree index on `(id_mission, id_conteneur)` |
| Q4 | Containers whose hazardous-material array contains `toxique` | GIN index on `matieres_dangereuses` (`text[]`) |

The [performance results](./performance/results.md) include a local before/after capture. For your own comparison, record the median `Execution Time` and shared buffer counts from `EXPLAIN (ANALYZE, BUFFERS)`, warm the database, run repeated captures, and keep the same row volume before and after.

### 3. Citus bonus: mono-node versus distributed

Start the PostgreSQL and Citus services:

```powershell
docker compose --profile citus up -d
```

Verify the two Citus workers:

```powershell
docker compose --profile citus exec -T citus-coordinator psql -U student -d port_capstone -c "SELECT * FROM citus_get_active_worker_nodes();"
```

Prepare and measure each copy:

```powershell
docker compose --profile citus exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /workspace/citus/02_prepare_single_node.sql
docker compose --profile citus exec -T citus-coordinator psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /workspace/citus/03_prepare_distributed.sql

docker compose --profile citus exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /workspace/citus/04_query_single_node.sql
docker compose --profile citus exec -T citus-coordinator psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /workspace/citus/05_query_distributed.sql
```

The Citus comparison reported locally for 87,998 manifest rows was approximately 240 ms on one PostgreSQL node and 386 ms on the Citus coordinator. The distributed plan used 32 adaptive tasks across shards. Citus was slower on this small laptop-scale dataset because of coordination overhead. Capture fresh measurements on the presentation machine rather than treating those example values as universal results.

Stop the lab without deleting data:

```powershell
docker compose --profile sql --profile graph --profile citus down
```


### 3.4 Daily Git workflow (everyone)
```bash
git checkout main && git pull                 # start fresh
git checkout -b feat/a-schema                 # one branch per task
# ... work ...
git add postgres/initdb/01_schema.sql
git commit -m "A: add port, quai, conteneur tables with constraints"
git push -u origin feat/a-schema
```
