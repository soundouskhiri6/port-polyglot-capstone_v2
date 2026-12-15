\timing on

\echo 'Q1 - Conteneurs frigorifiques au port entre -20 et -15 C'
EXPLAIN (ANALYZE, BUFFERS)
SELECT id_conteneur, code_iso, temp_cible, poids_actuel_kg
FROM conteneur
WHERE is_frigorifique
  AND statut = 'au_port'
  AND temp_cible BETWEEN -20 AND -15
ORDER BY temp_cible, id_conteneur
LIMIT 100;

\echo 'Q2 - Missions terminees arrivees au port 3 sur une semaine'
EXPLAIN (ANALYZE, BUFFERS)
SELECT id_mission, id_vehicule, id_port_depart, date_arrivee_prevue
FROM mission
WHERE id_port_arrivee = 3
  AND statut = 'terminee'
  AND date_arrivee_prevue >= timestamptz '2024-03-01 00:00:00+00'
  AND date_arrivee_prevue <  timestamptz '2024-03-08 00:00:00+00'
ORDER BY date_arrivee_prevue;

\echo 'Q3 - Manifeste du conteneur pour une mission'
EXPLAIN (ANALYZE, BUFFERS)
SELECT cm.id_mission, cm.id_conteneur, c.code_iso, cm.position_bord,
       cm.date_chargement, cm.date_dechargement
FROM conteneur_mission AS cm
JOIN conteneur AS c USING (id_conteneur)
WHERE cm.id_mission = (SELECT max(id_mission) FROM mission)
ORDER BY cm.id_conteneur;

\echo 'Q4 - Conteneurs contenant une matiere dangereuse toxique'
EXPLAIN (ANALYZE, BUFFERS)
SELECT id_conteneur, code_iso
FROM conteneur
WHERE matieres_dangereuses @> ARRAY['toxique']::text[];

\echo 'Q5 - Prochaine mission au depart du port 1'
EXPLAIN (ANALYZE, BUFFERS)
SELECT id_mission, id_port_arrivee, date_depart
FROM mission
WHERE id_port_depart = 1
  AND date_depart > timestamptz '2026-01-01 00:00:00+00'
ORDER BY date_depart, id_mission
LIMIT 1;
