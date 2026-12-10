\timing on

\echo 'Single PostgreSQL node: mission manifest aggregate'
EXPLAIN (ANALYZE, BUFFERS)
SELECT count(*) AS missions_with_containers,
       sum(container_count) AS containers,
       sum(total_verified_weight_kg) AS total_verified_weight_kg
FROM (
  SELECT id_mission,
         count(*) AS container_count,
         sum(coalesce(poids_verifie_kg, 0)) AS total_verified_weight_kg
  FROM citus_benchmark.manifest
  GROUP BY id_mission
) AS per_mission;
