-- PostgreSQL -> CSV. PostgreSQL remains the source of truth.
-- Files are written to the shared neo4j/import directory via /exports.
\copy (SELECT id_port, nom, ville FROM port ORDER BY id_port) TO '/exports/ports.csv' WITH (FORMAT csv, HEADER)
\copy (SELECT id_proprietaire, nom_compagnie, pays, code_compagnie FROM proprietaire ORDER BY id_proprietaire) TO '/exports/proprietaires.csv' WITH (FORMAT csv, HEADER)
\copy (SELECT id_vehicule, nom, immatriculation, tableoid::regclass::text AS type_navire FROM vehicule_transport ORDER BY id_vehicule) TO '/exports/navires.csv' WITH (FORMAT csv, HEADER)
\copy (SELECT code_iso, id_proprietaire, is_frigorifique::text AS is_frigorifique, temp_cible, statut FROM conteneur ORDER BY code_iso) TO '/exports/conteneurs.csv' WITH (FORMAT csv, HEADER)
\copy (SELECT id_mission, id_vehicule, id_port_depart, id_port_arrivee,
              to_char(date_depart AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"') AS date_depart,
              statut
       FROM mission
       ORDER BY id_mission) TO '/exports/missions.csv' WITH (FORMAT csv, HEADER)
\copy (SELECT cm.id_mission, c.code_iso
       FROM conteneur_mission cm
       JOIN conteneur c USING (id_conteneur)
       ORDER BY cm.id_mission, c.code_iso) TO '/exports/transports.csv' WITH (FORMAT csv, HEADER)
\copy (SELECT c.code_iso, v.id_port, cm.id_mission,
              to_char(v.d AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"') AS date_visite
       FROM conteneur_mission cm
       JOIN conteneur c USING (id_conteneur)
       JOIN mission m USING (id_mission)
       CROSS JOIN LATERAL (
         VALUES
           (m.id_port_depart, m.date_depart, m.statut IN ('en_cours', 'terminee')),
           (m.id_port_arrivee,
            COALESCE(m.date_arrivee_reelle, m.date_arrivee_prevue),
            m.statut = 'terminee')
       ) AS v(id_port, d, visite)
       WHERE v.visite
       ORDER BY c.code_iso, v.d) TO '/exports/visites.csv' WITH (FORMAT csv, HEADER)
