# Parts A + B: how to run

Run commands from the repository root with Docker Desktop running. For setup details, security tests, and the clean-start procedure, see [README.md](./README.md).

## Start the demo

```powershell
powershell -ExecutionPolicy Bypass -File .\postgres_neo4j\run_a_b.ps1
```

The script rebuilds only `port_capstone`, runs the PostgreSQL tests, exports CSV data, and loads it into Neo4j. PostgreSQL service credentials come from `docker-compose.yml`.

## Rerun the PostgreSQL tests

```powershell
docker compose --profile sql --profile graph exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /postgres_neo4j/partA/06_tests.sql
```

The tests cover the views and materialized-view refresh, role privileges, denied operations, and row-level security.

## Concurrency demo

Open a psql session in each of two terminals:

```powershell
docker compose --profile sql --profile graph exec postgres psql -U student -d port_capstone
```

In both sessions:

1. Run `BEGIN;` and then `CALL reserver_quai(5, 1, '2027-01-01', '2027-01-02');`.
2. Keep the first session open while running the same call in the second session; it waits for the quai lock.
3. Run `COMMIT;` in the first session. The second call then fails because the time range overlaps.

To repeat the demo, remove the first reservation as `student`:

```sql
DELETE FROM reservation_quai
WHERE id_quai = 5 AND date_debut = '2027-01-01';
```

## Neo4j

Open [Neo4j Browser](http://localhost:7474). The loader and example queries are in `neo4j/import/02_load.cypher` and `neo4j/import/03_queries.cypher`.
