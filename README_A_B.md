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

## PL/pgSQL rules and constraints

`reserver_quai` prevents a check-then-insert double booking under `READ COMMITTED`: its transaction-level advisory lock serializes reservations for the same quay, so a waiting call checks availability after the earlier call commits. The `pas_de_chevauchement` exclusion constraint is the database-level safeguard for overlapping confirmed reservations inserted outside the procedure.

The `tr_verifier_temperature_reefer` trigger enforces this project's reefer setpoint range of -30 C to +30 C. It validates configured target temperatures; it does not represent live temperature monitoring.

`mission.id_vehicule` is validated by a trigger rather than a foreign key because PostgreSQL table inheritance does not make a foreign key to `vehicule_transport` cover rows stored in its child tables. The `vehicule_disponible` function checks that the vehicle exists in the inherited table hierarchy and has no overlapping non-cancelled mission in the requested time window. The exclusion constraint `pas_de_chevauchement_mission_vehicule` also prevents overlapping assignments, including concurrent inserts. Canceled missions do not occupy a vehicle; time windows are half-open, so one mission may start exactly when another ends.

Check whether a vehicle is free for a proposed time window with:

```sql
SELECT vehicule_disponible(
  1, '2031-01-01 08:00+01', '2031-01-02 08:00+01'
);
```

The function returns `true` only if the vehicle exists and has no overlapping non-cancelled mission in that interval.

To find a suitable vehicle for a container in a proposed time window:

```sql
SELECT vehicule_capacite_disponible(
  1, '2031-01-01 08:00+01', '2031-01-02 08:00+01'
);
```

It returns the ID of the smallest available vehicle with enough capacity, or `NULL` if none fits. This is a read-only recommendation; it does not reserve the vehicle or create a mission.

## Mission loading check

Before adding a container, check whether the mission's vessel has enough payload capacity:

```sql
SELECT mission_peut_charger_conteneur(1, c.id_conteneur)
FROM conteneur c
WHERE NOT EXISTS (
  SELECT 1
  FROM conteneur_mission cm
  WHERE cm.id_mission = 1
    AND cm.id_conteneur = c.id_conteneur
)
ORDER BY c.id_conteneur
LIMIT 1;
```

The function compares the candidate container's weight plus the mission's current load with the vessel's capacity. It returns `false` if that container is already assigned or the load would exceed capacity; it raises an error for an unknown mission or container. This is a planning check, not a reservation or concurrency lock.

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
