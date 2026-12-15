-- Covering partial B-tree index for Q1 (reefer containers in port)
CREATE INDEX IF NOT EXISTS idx_conteneur_reefer_temperature ON conteneur (temp_cible, id_conteneur) INCLUDE (code_iso, poids_actuel_kg)
WHERE is_frigorifique
  AND statut = 'au_port';
-- Covering B-tree index for Q2 (missions by arrival port & ETA)
CREATE INDEX IF NOT EXISTS idx_mission_arrivee_date ON mission (id_port_arrivee, date_arrivee_prevue) INCLUDE (id_mission, id_vehicule, id_port_depart, statut);
-- Composite B-tree index for Q3 (manifest lookup & ordering)
CREATE INDEX IF NOT EXISTS idx_conteneur_mission_mission ON conteneur_mission (id_mission, id_conteneur);
-- B-tree index for finding the next mission leaving a port (seed route lookup)
CREATE INDEX IF NOT EXISTS idx_mission_depart_port_date ON mission (id_port_depart, date_depart, id_mission);
-- Additional B-tree indexes for prefix/status/FK filtering
CREATE INDEX IF NOT EXISTS idx_conteneur_code_iso_btree ON conteneur (code_iso);
CREATE INDEX IF NOT EXISTS idx_mission_statut_depart_btree ON mission (statut, date_depart);
CREATE INDEX IF NOT EXISTS idx_conteneur_mission_id_conteneur_btree ON conteneur_mission (id_conteneur);
-- GIN array index for containment searches on hazardous materials
CREATE INDEX IF NOT EXISTS idx_conteneur_matieres_dangereuses_gin
  ON conteneur USING gin (matieres_dangereuses);
-- BRIN index for append-ordered / time-clustered mission timestamps
CREATE INDEX IF NOT EXISTS idx_mission_date_depart_brin ON mission USING brin (date_depart) WITH (pages_per_range = 32);
ANALYZE conteneur;
ANALYZE mission;
ANALYZE conteneur_mission;