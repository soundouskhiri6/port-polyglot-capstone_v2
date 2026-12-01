-- Trigger : mission.id_vehicule doit exister dans la hierarchie des navires
CREATE FUNCTION verifier_vehicule() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  PERFORM 1 FROM vehicule_transport WHERE id_vehicule = NEW.id_vehicule FOR KEY SHARE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Navire % inexistant', NEW.id_vehicule;
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER trg_vehicule
BEFORE INSERT OR UPDATE OF id_vehicule ON mission
FOR EACH ROW EXECUTE FUNCTION verifier_vehicule();

-- Fonction 1 : le quai est-il libre sur ce creneau ?
CREATE FUNCTION quai_disponible(p_quai int, p_debut timestamptz, p_fin timestamptz)
RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT NOT EXISTS (
    SELECT 1 FROM reservation_quai
    WHERE id_quai = p_quai AND statut = 'confirmee'
      AND tstzrange(date_debut, date_fin) && tstzrange(p_debut, p_fin))
$$;

-- Fonction 2 : total des frais d'une mission
CREATE FUNCTION total_frais_mission(p_mission int)
RETURNS numeric LANGUAGE sql STABLE AS $$
  SELECT COALESCE(sum(f.montant_dzd), 0)
  FROM frais_portuaire f
  JOIN reservation_quai r USING (id_reservation)
  WHERE r.id_mission = p_mission
$$;

-- Procedure : operation critique (verrou sur la ligne du quai)
CREATE PROCEDURE reserver_quai(p_quai int, p_mission int,
                               p_debut timestamptz, p_fin timestamptz)
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM 1 FROM quai WHERE id_quai = p_quai FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Quai % inexistant', p_quai;
  END IF;
  IF NOT quai_disponible(p_quai, p_debut, p_fin) THEN
    RAISE EXCEPTION 'Quai % deja reserve sur ce creneau', p_quai;
  END IF;
  INSERT INTO reservation_quai (id_quai, id_mission, date_debut, date_fin)
  VALUES (p_quai, p_mission, p_debut, p_fin);
END $$;
-- Note : quai_disponible est STABLE ; appelee depuis une procedure en READ COMMITTED,
-- elle utilise le snapshot de l'instruction appelante, prise APRES l'attente du verrou.
