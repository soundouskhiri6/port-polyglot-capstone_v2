DROP SCHEMA IF EXISTS citus_benchmark CASCADE;
CREATE SCHEMA citus_benchmark;

CREATE TABLE citus_benchmark.manifest AS
SELECT id_mission,
       id_conteneur,
       position_bord,
       date_chargement,
       date_dechargement,
       poids_verifie_kg
FROM public.conteneur_mission;

DO $$
DECLARE
  row_count bigint;
BEGIN
  SELECT count(*) INTO row_count
  FROM citus_benchmark.manifest;

  IF row_count < 80000 THEN
    RAISE EXCEPTION 'Expected at least 80000 manifest rows, found %; load the Part C data first.',
      row_count;
  END IF;
END
$$;

ANALYZE citus_benchmark.manifest;

SELECT count(*) AS single_node_manifest_rows
FROM citus_benchmark.manifest;
