-- Composant A : logique PL/pgSQL, declencheurs et procedure de reservation

CREATE OR REPLACE FUNCTION vehicule_disponible(
  p_id_vehicule int,
  p_debut timestamptz,
  p_fin timestamptz,
  p_id_mission_exclue int DEFAULT NULL
) RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT p_debut IS NOT NULL
     AND p_fin IS NOT NULL
     AND p_fin > p_debut
     AND EXISTS (
       SELECT 1
       -- No ONLY: PostgreSQL includes inherited vehicle subtypes.
       FROM vehicule_transport
       WHERE id_vehicule = p_id_vehicule
     )
     AND NOT EXISTS (
       SELECT 1
       FROM mission m
       WHERE m.id_vehicule = p_id_vehicule
         AND m.statut <> 'annulee'
         AND (p_id_mission_exclue IS NULL OR m.id_mission <> p_id_mission_exclue)
         AND tstzrange(
               m.date_depart,
               COALESCE(m.date_arrivee_reelle, m.date_arrivee_prevue),
               '[)'
             ) && tstzrange(p_debut, p_fin, '[)')
     );
$$;

CREATE OR REPLACE FUNCTION vehicule_capacite_disponible(
  p_id_conteneur int,
  p_debut timestamptz,
  p_fin timestamptz
) RETURNS int
LANGUAGE sql
STABLE
AS $$
  SELECT v.id_vehicule
  FROM vehicule_transport v
  JOIN conteneur c ON c.id_conteneur = p_id_conteneur
  WHERE v.capacite_tonnes * 1000 >= c.poids_actuel_kg
    AND vehicule_disponible(v.id_vehicule, p_debut, p_fin)
  ORDER BY v.capacite_tonnes * 1000 - c.poids_actuel_kg, v.id_vehicule
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION verifier_vehicule_mission()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM vehicule_transport
    WHERE id_vehicule = NEW.id_vehicule
  ) THEN
    RAISE EXCEPTION 'Vehicule % inexistant', NEW.id_vehicule
      USING ERRCODE = '23503';
  END IF;

  IF NEW.date_arrivee_prevue <= NEW.date_depart
     OR (NEW.date_arrivee_reelle IS NOT NULL
         AND NEW.date_arrivee_reelle <= NEW.date_depart) THEN
    RETURN NEW;
  END IF;

  IF NEW.statut <> 'annulee'
     AND NOT vehicule_disponible(
       NEW.id_vehicule,
       NEW.date_depart,
       COALESCE(NEW.date_arrivee_reelle, NEW.date_arrivee_prevue),
       NEW.id_mission
     ) THEN
    RAISE EXCEPTION 'Vehicule % indisponible sur la periode demandee', NEW.id_vehicule
      USING ERRCODE = '23P01';
  END IF;

  RETURN NEW;
END;
$$;

DROP FUNCTION IF EXISTS vehicule_existe(int);
DROP TRIGGER IF EXISTS tr_verifier_vehicule_mission ON mission;
CREATE TRIGGER tr_verifier_vehicule_mission
BEFORE INSERT OR UPDATE ON mission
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

CREATE OR REPLACE FUNCTION mission_peut_charger_conteneur(
  p_id_mission int,
  p_id_conteneur int
) RETURNS boolean
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
  v_id_vehicule int;
  v_capacite_kg numeric;
  v_poids_conteneur numeric;
  v_poids_charge numeric;
BEGIN
  SELECT id_vehicule
  INTO v_id_vehicule
  FROM mission
  WHERE id_mission = p_id_mission;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Mission % inexistante', p_id_mission
      USING ERRCODE = 'P0002';
  END IF;

  SELECT capacite_tonnes * 1000
  INTO v_capacite_kg
  FROM vehicule_transport
  WHERE id_vehicule = v_id_vehicule;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Vehicule % de la mission % inexistant',
      v_id_vehicule, p_id_mission
      USING ERRCODE = 'P0002';
  END IF;

  SELECT poids_actuel_kg
  INTO v_poids_conteneur
  FROM conteneur
  WHERE id_conteneur = p_id_conteneur;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Conteneur % inexistant', p_id_conteneur
      USING ERRCODE = 'P0002';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM conteneur_mission
    WHERE id_mission = p_id_mission
      AND id_conteneur = p_id_conteneur
  ) THEN
    RETURN false;
  END IF;

  SELECT COALESCE(sum(COALESCE(cm.poids_verifie_kg, c.poids_actuel_kg)), 0)
  INTO v_poids_charge
  FROM conteneur_mission cm
  JOIN conteneur c USING (id_conteneur)
  WHERE cm.id_mission = p_id_mission;

  RETURN v_poids_charge + v_poids_conteneur <= v_capacite_kg;
END;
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

  -- Prevents check-then-insert double booking under READ COMMITTED:
  -- calls for this quay serialize, and the second call rechecks after the lock.
  -- pas_de_chevauchement also rejects overlapping inserts that bypass this procedure.
  PERFORM pg_advisory_xact_lock(p_id_quai);

  IF NOT quai_disponible(p_id_quai, p_debut, p_fin) THEN
    RAISE EXCEPTION 'Quai % deja reserve sur ce creneau', p_id_quai;
  END IF;

  INSERT INTO reservation_quai (id_quai, id_mission, date_debut, date_fin)
  VALUES (p_id_quai, p_id_mission, p_debut, p_fin);
END;
$$;

CREATE OR REPLACE FUNCTION verifier_temperature_reefer()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.is_frigorifique
     AND NEW.temp_cible IS NOT NULL
     AND NEW.temp_cible NOT BETWEEN -30 AND 30 THEN
    RAISE EXCEPTION 'Temperature cible reefer hors plage autorisee (-30 a 30 C)'
      USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS tr_verifier_temperature_reefer ON conteneur;
CREATE TRIGGER tr_verifier_temperature_reefer
BEFORE INSERT OR UPDATE OF is_frigorifique, temp_cible ON conteneur
FOR EACH ROW EXECUTE FUNCTION verifier_temperature_reefer();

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
