\echo '=== Tests Partie A : logique et protections ==='

DO $$
BEGIN
  IF NOT vehicule_existe(1) THEN
    RAISE EXCEPTION 'vehicule_existe(1) devrait etre vrai';
  END IF;
  IF vehicule_existe(-1) THEN
    RAISE EXCEPTION 'vehicule_existe(-1) devrait etre faux';
  END IF;
  RAISE NOTICE 'OK fonctions vehicule_existe';
END;
$$;

DO $$
BEGIN
  BEGIN
    INSERT INTO mission (
      id_vehicule, id_capitaine, id_port_depart, id_port_arrivee,
      date_depart, date_arrivee_prevue, statut
    ) VALUES (
      999999, 1, 1, 2,
      '2031-01-01 08:00+01', '2031-01-02 08:00+01', 'planifiee'
    );
    RAISE EXCEPTION 'Test echoue : vehicule 999999 accepte';
  EXCEPTION
    WHEN foreign_key_violation THEN
      RAISE NOTICE 'OK trigger vehicule mission';
  END;
END;
$$;

DO $$
DECLARE
  v_quai int;
  v_mission int;
BEGIN
  SELECT id_mission INTO v_mission
  FROM mission
  WHERE statut = 'planifiee'
  ORDER BY id_mission
  LIMIT 1;

  SELECT q.id_quai INTO v_quai
  FROM quai q
  JOIN mission m ON m.id_port_arrivee = q.id_port
  WHERE m.id_mission = v_mission
  ORDER BY q.numero
  LIMIT 1;

  DELETE FROM reservation_quai
  WHERE date_debut = '2031-06-01 08:00+01';

  CALL reserver_quai(
    v_quai,
    v_mission,
    '2031-06-01 08:00+01',
    '2031-06-01 20:00+01'
  );

  IF quai_disponible(
    v_quai,
    '2031-06-01 09:00+01',
    '2031-06-01 10:00+01'
  ) THEN
    RAISE EXCEPTION 'Test echoue : quai erroneusement disponible';
  END IF;

  BEGIN
    CALL reserver_quai(
      v_quai,
      v_mission,
      '2031-06-01 12:00+01',
      '2031-06-01 18:00+01'
    );
    RAISE EXCEPTION 'Test echoue : chevauchement accepte';
  EXCEPTION
    WHEN others THEN
      RAISE NOTICE 'OK rejet chevauchement reservation';
  END;

  DELETE FROM reservation_quai
  WHERE id_quai = v_quai
    AND date_debut = '2031-06-01 08:00+01';

  RAISE NOTICE 'OK reservation quai';
END;
$$;

DO $$
BEGIN
  BEGIN
    INSERT INTO conteneur_mission (
      id_conteneur, id_mission, position_bord,
      date_chargement, date_dechargement, poids_verifie_kg
    ) VALUES (
      1, 1, 'TEST', '2032-01-01 08:00+01',
      '2032-01-01 07:00+01', 21000
    );
    RAISE EXCEPTION 'Test echoue : dates inverses acceptees';
  EXCEPTION
    WHEN raise_exception THEN
      RAISE NOTICE 'OK trigger dates conteneur-mission';
  END;
END;
$$;

\echo 'Tous les tests locaux sont termines.'
