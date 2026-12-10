CREATE EXTENSION IF NOT EXISTS postgres_fdw;

DROP SCHEMA IF EXISTS source_pg CASCADE;
DROP SERVER IF EXISTS source_postgres CASCADE;

CREATE SERVER source_postgres
  FOREIGN DATA WRAPPER postgres_fdw
  OPTIONS (host 'postgres', port '5432', dbname 'port_capstone');

CREATE USER MAPPING FOR student
  SERVER source_postgres
  OPTIONS (user 'student', password 'student');

CREATE SCHEMA source_pg;
IMPORT FOREIGN SCHEMA citus_benchmark
  LIMIT TO (manifest)
  FROM SERVER source_postgres
  INTO source_pg;

DROP SCHEMA IF EXISTS citus_benchmark CASCADE;
CREATE SCHEMA citus_benchmark;

CREATE TABLE citus_benchmark.manifest AS
SELECT id_mission,
       id_conteneur,
       position_bord,
       date_chargement,
       date_dechargement,
       poids_verifie_kg
FROM source_pg.manifest;

SELECT create_distributed_table('citus_benchmark.manifest', 'id_mission');

ANALYZE citus_benchmark.manifest;

SELECT count(*) AS distributed_manifest_rows
FROM citus_benchmark.manifest;
