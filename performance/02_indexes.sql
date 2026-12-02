CREATE INDEX idx_conteneur_reefer_temperature
  ON conteneur (temp_cible, id_conteneur)
  INCLUDE (code_iso, poids_actuel_kg)
  WHERE is_frigorifique AND statut = 'au_port';

CREATE INDEX idx_mission_arrivee_date
  ON mission (id_port_arrivee, date_arrivee_prevue)
  INCLUDE (id_mission, id_vehicule, id_port_depart, statut);

CREATE INDEX idx_conteneur_mission_mission
  ON conteneur_mission (id_mission, id_conteneur);

ANALYZE conteneur;
ANALYZE mission;
ANALYZE conteneur_mission;
