-- Donnees supplementaires pour les mesures du composant C.
-- A executer une seule fois apres le chargement de partA/05_seed.sql.
-- 80 000 conteneurs, 40 000 missions et 80 000 associations (200 000 lignes).
-- Les missions sont espacees de deux jours par vehicule et restent hors des donnees de reference.

BEGIN;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM conteneur WHERE code_iso LIKE 'PFXX%') THEN
    RAISE EXCEPTION 'Les donnees PFXX existent deja. Reinitialisez port_capstone avant de relancer ce script.';
  END IF;
  IF (SELECT count(*) FROM port) < 2
     OR (SELECT count(*) FROM capitaine) = 0
     OR (SELECT count(*) FROM proprietaire) = 0
     OR (SELECT count(*) FROM vehicule_transport) = 0 THEN
    RAISE EXCEPTION 'Chargez d''abord le schema et les donnees de reference du composant A.';
  END IF;
END
$$;

CREATE TEMP TABLE benchmark_containers ON COMMIT DROP AS
WITH refs AS (
  SELECT array_agg(id_proprietaire ORDER BY id_proprietaire) AS proprietaires
  FROM proprietaire
),
source AS (
  SELECT i,
         i % 5 = 0 AS is_reefer,
         CASE
           WHEN i % 5 <> 0 THEN NULL
           WHEN i % 3 = 0 THEN -18
           WHEN i % 3 = 1 THEN -5
           ELSE 4
         END AS temperature,
         CASE WHEN i % 23 = 0 THEN 'en_inspection' ELSE 'au_port' END AS statut
  FROM generate_series(1, 80000) AS series(i)
),
inserted AS (
  INSERT INTO conteneur (
    code_iso, id_proprietaire, is_frigorifique, temp_cible, dimensions,
    matieres_dangereuses, poids_max_kg, poids_actuel_kg, statut
  )
  SELECT 'PFXX' || lpad(source.i::text, 7, '0'),
         refs.proprietaires[((source.i - 1) % cardinality(refs.proprietaires)) + 1],
         source.is_reefer,
         source.temperature,
         ROW(6.06, 2.44, 2.59)::dimensions_t,
         CASE WHEN source.i % 100 = 0
              THEN ARRAY[(ARRAY['inflammable','corrosif','toxique','gaz'])[1 + (source.i / 100) % 4]]
              ELSE '{}'::text[] END,
         30480,
         1000 + (source.i % 28000),
         source.statut
  FROM source CROSS JOIN refs
  RETURNING id_conteneur
)
SELECT id_conteneur,
       row_number() OVER (ORDER BY id_conteneur)::integer AS sequence
FROM inserted;

CREATE TEMP TABLE benchmark_missions ON COMMIT DROP AS
WITH refs AS (
  SELECT
    (SELECT array_agg(id_vehicule ORDER BY id_vehicule) FROM vehicule_transport) AS vehicules,
    (SELECT array_agg(id_capitaine ORDER BY id_capitaine) FROM capitaine) AS capitaines,
    (SELECT array_agg(id_port ORDER BY id_port) FROM port) AS ports
),
source AS (
  SELECT i,
         timestamptz '2022-01-01 00:00:00+00'
           + ((i - 1) / 60) * interval '2 days'
           + ((i - 1) % 60) * interval '1 minute' AS depart
  FROM generate_series(1, 40000) AS series(i)
),
inserted AS (
  INSERT INTO mission (
    id_vehicule, id_capitaine, id_port_depart, id_port_arrivee,
    date_depart, date_arrivee_prevue, date_arrivee_reelle, statut
  )
  SELECT refs.vehicules[((source.i - 1) % cardinality(refs.vehicules)) + 1],
         refs.capitaines[((source.i - 1) % cardinality(refs.capitaines)) + 1],
         refs.ports[((source.i - 1) % cardinality(refs.ports)) + 1],
         refs.ports[(source.i % cardinality(refs.ports)) + 1],
         source.depart,
         source.depart + interval '34 hours',
         source.depart + interval '36 hours',
         'terminee'
  FROM source CROSS JOIN refs
  RETURNING id_mission, date_depart, date_arrivee_reelle
)
SELECT id_mission,
       date_depart,
       date_arrivee_reelle,
       row_number() OVER (ORDER BY id_mission)::integer AS sequence
FROM inserted;

INSERT INTO conteneur_mission (
  id_conteneur, id_mission, position_bord, date_chargement,
  date_dechargement, poids_verifie_kg
)
SELECT containers.id_conteneur,
       missions.id_mission,
       format('B%s-R%s-T%s',
              1 + containers.sequence % 20,
              1 + containers.sequence % 8,
              1 + containers.sequence % 6),
       missions.date_depart - interval '1 hour',
       missions.date_arrivee_reelle + interval '1 hour',
       NULL
FROM benchmark_containers AS containers
JOIN benchmark_missions AS missions
  ON missions.sequence = ((containers.sequence * 17 - 1) % 40000) + 1;

DO $$
DECLARE
  generated_rows bigint;
BEGIN
  SELECT (SELECT count(*) FROM benchmark_containers)
       + (SELECT count(*) FROM benchmark_missions)
       + (SELECT count(*)
          FROM conteneur_mission cm
          JOIN benchmark_containers bc USING (id_conteneur))
  INTO generated_rows;

  IF generated_rows < 200000 THEN
    RAISE EXCEPTION 'Le jeu de mesure contient seulement % lignes ; minimum requis : 200000.',
      generated_rows;
  END IF;
END
$$;

ANALYZE conteneur;
ANALYZE mission;
ANALYZE conteneur_mission;

SELECT 'conteneurs' AS table_name, count(*) AS inserted_rows
FROM benchmark_containers
UNION ALL
SELECT 'missions', count(*) FROM benchmark_missions
UNION ALL
SELECT 'conteneur_mission', count(*)
FROM conteneur_mission cm
JOIN benchmark_containers bc USING (id_conteneur)
UNION ALL
SELECT 'TOTAL',
       (SELECT count(*) FROM benchmark_containers)
       + (SELECT count(*) FROM benchmark_missions)
       + (SELECT count(*)
          FROM conteneur_mission cm
          JOIN benchmark_containers bc USING (id_conteneur));

COMMIT;
