# Parts A + B: how to run

Put the `postgres_neo4j` folder next to `docker-compose.yml` (port-polyglot-capstone/postgres_neo4j).
It does not overwrite your existing files.

## Run (PowerShell, Docker Desktop started)
    cd "C:\Users\ZY LAPTOP\Desktop\port_polyglot_capston\port-polyglot-capstone"
    powershell -ExecutionPolicy Bypass -File .\postgres_neo4j\run_a_b.ps1

The script drops and recreates only the database `port_capstone`, then loads Neo4j.
Assumptions: compose services are named `postgres` and `neo4j`; Neo4j login comes from NEO4J_AUTH.

## Show Part A
    docker compose cp postgres_neo4j postgres:/tmp/postgres_neo4j
    docker compose exec postgres sh -c 'psql -U ${POSTGRES_USER:-postgres} -d port_capstone -f /tmp/postgres_neo4j/partA/06_tests.sql'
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
    powershell -ExecutionPolicy Bypass -File .\postgres_neo4j\run_a_b.ps1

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
