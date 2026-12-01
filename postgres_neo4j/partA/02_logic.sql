-- Composant A : logique PL/pgSQL, declencheurs et procedure de reservation

CREATE OR REPLACE FUNCTION vehicule_existe(p_id_vehicule int)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM vehicule_transport
    WHERE id_vehicule = p_id_vehicule
  );
$$;

CREATE OR REPLACE FUNCTION verifier_vehicule_mission()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF NOT vehicule_existe(NEW.id_vehicule) THEN
    RAISE EXCEPTION 'Vehicule % inexistant', NEW.id_vehicule
      USING ERRCODE = '23503';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS tr_verifier_vehicule_mission ON mission;
CREATE TRIGGER tr_verifier_vehicule_mission
BEFORE INSERT OR UPDATE OF id_vehicule ON mission
FOR EACH ROW EXECUTE FUNCTION verifier_vehicule_mission();

CREATE OR REPLACE FUNCTION quai_disponible(
  p_id_quai int,
  p_debut timestamptz,
  p_fin timestamptz
) RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT NOT EXISTS (
    SELECT 1
    FROM reservation_quai
    WHERE id_quai = p_id_quai
      AND statut = 'confirmee'
      AND tstzrange(date_debut, date_fin) && tstzrange(p_debut, p_fin)
  );
$$;

CREATE OR REPLACE PROCEDURE reserver_quai(
  p_id_quai int,
  p_id_mission int,
  p_debut timestamptz,
  p_fin timestamptz
)
LANGUAGE plpgsql
AS $$
DECLARE
  v_port_quai int;
  v_port_mission int;
BEGIN
  IF p_fin <= p_debut THEN
    RAISE EXCEPTION 'Creneau invalide : la fin doit etre apres le debut';
  END IF;

  SELECT id_port INTO v_port_quai
  FROM quai
  WHERE id_quai = p_id_quai;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Quai % inexistant', p_id_quai;
  END IF;

  SELECT id_port_arrivee INTO v_port_mission
  FROM mission
  WHERE id_mission = p_id_mission;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Mission % inexistante', p_id_mission;
  END IF;

  IF v_port_quai <> v_port_mission THEN
    RAISE EXCEPTION 'Le quai % n appartient pas au port d arrivee de la mission %',
      p_id_quai, p_id_mission;
  END IF;

  -- Verrouille tout le creneau logique pour ce quai dans la transaction courante.
  -- Le deuxieme appel attend, puis re-verifie au lieu d'ecrire un doublon.
  PERFORM pg_advisory_xact_lock(p_id_quai);

  IF NOT quai_disponible(p_id_quai, p_debut, p_fin) THEN
    RAISE EXCEPTION 'Quai % deja reserve sur ce creneau', p_id_quai;
  END IF;

  INSERT INTO reservation_quai (id_quai, id_mission, date_debut, date_fin)
  VALUES (p_id_quai, p_id_mission, p_debut, p_fin);
END;
$$;

CREATE OR REPLACE FUNCTION verifier_conteneur_mission()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
  v_poids_max numeric(8,2);
BEGIN
  SELECT poids_max_kg INTO v_poids_max
  FROM conteneur
  WHERE id_conteneur = NEW.id_conteneur;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Conteneur % inexistant', NEW.id_conteneur
      USING ERRCODE = '23503';
  END IF;

  IF NEW.poids_verifie_kg IS NOT NULL
     AND NEW.poids_verifie_kg > v_poids_max THEN
    RAISE EXCEPTION 'Poids verifie superieur au poids maximum du conteneur';
  END IF;

  IF NEW.date_dechargement IS NOT NULL
     AND NEW.date_dechargement <= NEW.date_chargement THEN
    RAISE EXCEPTION 'La date de dechargement doit etre apres le chargement';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS tr_verifier_conteneur_mission ON conteneur_mission;
CREATE TRIGGER tr_verifier_conteneur_mission
BEFORE INSERT OR UPDATE ON conteneur_mission
FOR EACH ROW EXECUTE FUNCTION verifier_conteneur_mission();

CREATE MATERIALIZED VIEW mv_frais_par_port AS
SELECT p.id_port,
       p.nom AS nom_port,
       COUNT(r.id_reservation) AS nombre_reservations,
       COALESCE(SUM(f.montant_dzd), 0)::numeric(14,2) AS total_frais_dzd
FROM port p
JOIN quai q ON q.id_port = p.id_port
JOIN reservation_quai r ON r.id_quai = q.id_quai
LEFT JOIN frais_portuaire f ON f.id_reservation = r.id_reservation
GROUP BY p.id_port, p.nom
WITH NO DATA;

CREATE UNIQUE INDEX mv_frais_par_port_id_port ON mv_frais_par_port(id_port);
