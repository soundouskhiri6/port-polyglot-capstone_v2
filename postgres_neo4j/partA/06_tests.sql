\echo '=== Tests Partie A : logique et protections ==='

DO $$
BEGIN
  IF NOT vehicule_disponible(
    1, '2031-01-01 08:00+01', '2031-01-02 08:00+01'
  ) THEN
    RAISE EXCEPTION 'Vehicule 1 devrait etre disponible en 2031';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM ONLY cargo_classique)
     OR NOT vehicule_disponible((
       SELECT id_vehicule FROM ONLY cargo_classique ORDER BY id_vehicule LIMIT 1
     ), '2031-01-01 08:00+01', '2031-01-02 08:00+01') THEN
    RAISE EXCEPTION 'Vehicule cargo herite devrait etre reconnu comme disponible';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM ONLY petrolier)
     OR NOT vehicule_disponible((
       SELECT id_vehicule FROM ONLY petrolier ORDER BY id_vehicule LIMIT 1
     ), '2031-01-01 08:00+01', '2031-01-02 08:00+01') THEN
    RAISE EXCEPTION 'Petrolier herite devrait etre reconnu comme disponible';
  END IF;
  IF vehicule_disponible(
    1, '2026-01-03 18:30+01', '2026-01-04 08:00+01'
  ) THEN
    RAISE EXCEPTION 'Vehicule 1 devrait etre indisponible pendant la mission 1';
  END IF;
  IF NOT vehicule_disponible(
    1, '2026-01-02 08:00+01', '2026-01-03 19:00+01', 1
  ) THEN
    RAISE EXCEPTION 'La mission courante devrait etre ignoree lors de sa propre mise a jour';
  END IF;
  IF vehicule_disponible(
    -1, '2031-01-01 08:00+01', '2031-01-02 08:00+01'
  ) THEN
    RAISE EXCEPTION 'Un vehicule inexistant ne devrait pas etre disponible';
  END IF;
  IF vehicule_disponible(
    1, '2031-01-02 08:00+01', '2031-01-01 08:00+01'
  ) THEN
    RAISE EXCEPTION 'Un creneau invalide ne devrait pas etre disponible';
  END IF;
  RAISE NOTICE 'OK fonctions vehicule_disponible';
END;
$$;

DO $$
DECLARE
  v_id_vehicule int;
  v_capacite_kg numeric;
  v_poids_kg numeric;
BEGIN
  v_id_vehicule := vehicule_capacite_disponible(
    1, '2031-01-01 08:00+01', '2031-01-02 08:00+01'
  );

  IF v_id_vehicule IS NULL THEN
    RAISE EXCEPTION 'Aucun vehicule adapte trouve pour le conteneur 1';
  END IF;

  SELECT v.capacite_tonnes * 1000, c.poids_actuel_kg
  INTO v_capacite_kg, v_poids_kg
  FROM vehicule_transport v
  CROSS JOIN conteneur c
  WHERE v.id_vehicule = v_id_vehicule
    AND c.id_conteneur = 1;

  IF v_capacite_kg < v_poids_kg
     OR NOT vehicule_disponible(
       v_id_vehicule, '2031-01-01 08:00+01', '2031-01-02 08:00+01'
     ) THEN
    RAISE EXCEPTION 'Le vehicule retourne ne respecte pas les criteres';
  END IF;

  IF vehicule_capacite_disponible(
       -1, '2031-01-01 08:00+01', '2031-01-02 08:00+01'
     ) IS NOT NULL THEN
    RAISE EXCEPTION 'Un conteneur inexistant ne devrait pas retourner de vehicule';
  END IF;

  RAISE NOTICE 'OK recherche du vehicule adapte a la capacite';
END;
$$;

DO $$
BEGIN
  BEGIN
    INSERT INTO mission (
      id_vehicule, id_capitaine, id_port_depart, id_port_arrivee,
      date_depart, date_arrivee_prevue, statut
    ) VALUES (
      1, 1, 1, 2,
      '2026-01-03 18:30+01', '2026-01-04 08:00+01', 'planifiee'
    );
    RAISE EXCEPTION 'Test echoue : vehicule deja occupe accepte';
  EXCEPTION WHEN exclusion_violation THEN
    IF SQLERRM <> 'Vehicule 1 indisponible sur la periode demandee' THEN
      RAISE;
    END IF;
    RAISE NOTICE 'OK trigger rejette un chevauchement de mission';
  END;
END;
$$;

DO $$
DECLARE
  v_conteneur_candidat int;
  v_vehicule_test int;
  v_mission_test int;
BEGIN
  IF mission_peut_charger_conteneur(1, 1) THEN
    RAISE EXCEPTION 'Test echoue : conteneur deja charge accepte';
  END IF;

  SELECT c.id_conteneur
  INTO v_conteneur_candidat
  FROM conteneur c
  WHERE NOT EXISTS (
    SELECT 1
    FROM conteneur_mission cm
    WHERE cm.id_mission = 1
      AND cm.id_conteneur = c.id_conteneur
  )
  ORDER BY c.id_conteneur
  LIMIT 1;

  IF NOT FOUND OR NOT mission_peut_charger_conteneur(1, v_conteneur_candidat) THEN
    RAISE EXCEPTION 'Test echoue : mission capable de charger le conteneur refuse';
  END IF;

  INSERT INTO vehicule_transport (
    nom, immatriculation, capacite_tonnes, annee_construction, pavillon
  )
  VALUES (
    'Vessel capacity test',
    'TEST-CAP-' || txid_current(),
    0.01,
    2020,
    'TEST'
  )
  RETURNING id_vehicule INTO v_vehicule_test;

  INSERT INTO mission (
    id_vehicule, id_capitaine, id_port_depart, id_port_arrivee,
    date_depart, date_arrivee_prevue, statut
  )
  VALUES (
    v_vehicule_test, 1, 1, 2,
    '2031-01-01 08:00+01', '2031-01-02 08:00+01', 'planifiee'
  )
  RETURNING id_mission INTO v_mission_test;

  IF mission_peut_charger_conteneur(v_mission_test, 1) THEN
    RAISE EXCEPTION 'Test echoue : depassement de capacite accepte';
  END IF;

  DELETE FROM mission WHERE id_mission = v_mission_test;
  DELETE FROM vehicule_transport WHERE id_vehicule = v_vehicule_test;

  BEGIN
    PERFORM mission_peut_charger_conteneur(-1, 1);
    RAISE EXCEPTION 'Test echoue : mission inexistante acceptee';
  EXCEPTION WHEN no_data_found THEN
    RAISE NOTICE 'OK mission_peut_charger_conteneur rejette une mission inexistante';
  END;

  BEGIN
    PERFORM mission_peut_charger_conteneur(1, -1);
    RAISE EXCEPTION 'Test echoue : conteneur inexistant accepte';
  EXCEPTION WHEN no_data_found THEN
    RAISE NOTICE 'OK mission_peut_charger_conteneur rejette un conteneur inexistant';
  END;

  RAISE NOTICE 'OK controle de capacite de mission';
END;
$$;

DO $$
DECLARE
  v_temp_cible numeric(5,2);
  v_temp_invalide numeric(5,2);
BEGIN
  SELECT temp_cible
  INTO v_temp_cible
  FROM conteneur
  WHERE code_iso = 'MARU0000001'
    AND is_frigorifique;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Test impossible : conteneur reefer MARU0000001 introuvable';
  END IF;

  FOREACH v_temp_invalide IN ARRAY ARRAY[-31::numeric, 31::numeric]
  LOOP
    BEGIN
      UPDATE conteneur
      SET temp_cible = v_temp_invalide
      WHERE code_iso = 'MARU0000001';
      RAISE EXCEPTION 'Test echoue : temperature reefer hors plage acceptee';
    EXCEPTION WHEN check_violation THEN
      RAISE NOTICE 'OK trigger rejette la temperature reefer % C', v_temp_invalide;
    END;
  END LOOP;

  UPDATE conteneur
  SET temp_cible = -30
  WHERE code_iso = 'MARU0000001';
  UPDATE conteneur
  SET temp_cible = 30
  WHERE code_iso = 'MARU0000001';
  UPDATE conteneur
  SET temp_cible = v_temp_cible
  WHERE code_iso = 'MARU0000001';
  RAISE NOTICE 'OK limites reefer -30 C et 30 C acceptees; donnee restauree';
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
  v_conteneur_candidat int;
  v_vehicule_test int;
  v_mission_test int;
BEGIN
  IF mission_peut_charger_conteneur(1, 1) THEN
    RAISE EXCEPTION 'Test echoue : conteneur deja charge accepte';
  END IF;

  SELECT c.id_conteneur
  INTO v_conteneur_candidat
  FROM conteneur c
  WHERE NOT EXISTS (
    SELECT 1
    FROM conteneur_mission cm
    WHERE cm.id_mission = 1
      AND cm.id_conteneur = c.id_conteneur
  )
  ORDER BY c.id_conteneur
  LIMIT 1;

  IF NOT FOUND OR NOT mission_peut_charger_conteneur(1, v_conteneur_candidat) THEN
    RAISE EXCEPTION 'Test echoue : mission capable de charger le conteneur refuse';
  END IF;

  INSERT INTO vehicule_transport (
    nom, immatriculation, capacite_tonnes, annee_construction, pavillon
  )
  VALUES (
    'Vessel capacity test',
    'TEST-CAP-' || txid_current(),
    0.01,
    2020,
    'TEST'
  )
  RETURNING id_vehicule INTO v_vehicule_test;

  INSERT INTO mission (
    id_vehicule, id_capitaine, id_port_depart, id_port_arrivee,
    date_depart, date_arrivee_prevue, statut
  )
  VALUES (
    v_vehicule_test, 1, 1, 2,
    '2031-01-01 08:00+01', '2031-01-02 08:00+01', 'planifiee'
  )
  RETURNING id_mission INTO v_mission_test;

  IF mission_peut_charger_conteneur(v_mission_test, 1) THEN
    RAISE EXCEPTION 'Test echoue : depassement de capacite accepte';
  END IF;

  DELETE FROM mission WHERE id_mission = v_mission_test;
  DELETE FROM vehicule_transport WHERE id_vehicule = v_vehicule_test;

  BEGIN
    PERFORM mission_peut_charger_conteneur(-1, 1);
    RAISE EXCEPTION 'Test echoue : mission inexistante acceptee';
  EXCEPTION WHEN no_data_found THEN
    RAISE NOTICE 'OK mission_peut_charger_conteneur rejette une mission inexistante';
  END;

  BEGIN
    PERFORM mission_peut_charger_conteneur(1, -1);
    RAISE EXCEPTION 'Test echoue : conteneur inexistant accepte';
  EXCEPTION WHEN no_data_found THEN
    RAISE NOTICE 'OK mission_peut_charger_conteneur rejette un conteneur inexistant';
  END;

  RAISE NOTICE 'OK controle de capacite de mission';
END;
$$;

DO $$
DECLARE
  v_temp_cible numeric(5,2);
  v_temp_invalide numeric(5,2);
BEGIN
  SELECT temp_cible
  INTO v_temp_cible
  FROM conteneur
  WHERE code_iso = 'MARU0000001'
    AND is_frigorifique;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Test impossible : conteneur reefer MARU0000001 introuvable';
  END IF;

  FOREACH v_temp_invalide IN ARRAY ARRAY[-31::numeric, 31::numeric]
  LOOP
    BEGIN
      UPDATE conteneur
      SET temp_cible = v_temp_invalide
      WHERE code_iso = 'MARU0000001';
      RAISE EXCEPTION 'Test echoue : temperature reefer hors plage acceptee';
    EXCEPTION WHEN check_violation THEN
      RAISE NOTICE 'OK trigger rejette la temperature reefer % C', v_temp_invalide;
    END;
  END LOOP;

  UPDATE conteneur
  SET temp_cible = -30
  WHERE code_iso = 'MARU0000001';
  UPDATE conteneur
  SET temp_cible = 30
  WHERE code_iso = 'MARU0000001';
  UPDATE conteneur
  SET temp_cible = v_temp_cible
  WHERE code_iso = 'MARU0000001';
  RAISE NOTICE 'OK limites reefer -30 C et 30 C acceptees; donnee restauree';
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

  BEGIN
    INSERT INTO reservation_quai (id_quai, id_mission, date_debut, date_fin)
    VALUES (
      v_quai, v_mission,
      '2031-06-01 10:00+01', '2031-06-01 11:00+01'
    );
    RAISE EXCEPTION 'Test echoue : exclusion n a pas bloque un chevauchement direct';
  EXCEPTION WHEN exclusion_violation THEN
    RAISE NOTICE 'OK contrainte exclusion contre un INSERT direct chevauchant';
  END;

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
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE 'Quai % deja reserve sur ce creneau' THEN
      RAISE;
    END IF;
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
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> 'La date de dechargement doit etre apres le chargement' THEN
      RAISE;
    END IF;
    RAISE NOTICE 'OK trigger dates conteneur-mission';
  END;
END;
$$;

\echo '=== Tests vues, rafraichissement et permissions ==='

REFRESH MATERIALIZED VIEW mv_frais_par_port;

DO $$
DECLARE
  v_mv_total numeric;
  v_source_total numeric;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM v_manifeste) THEN
    RAISE EXCEPTION 'Test echoue : v_manifeste est vide';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM mv_frais_par_port) THEN
    RAISE EXCEPTION 'Test echoue : la vue materialisee est vide apres refresh';
  END IF;

  SELECT COALESCE(sum(total_dzd), 0) INTO v_mv_total
  FROM mv_frais_par_port;
  SELECT COALESCE(sum(montant_dzd), 0) INTO v_source_total
  FROM frais_portuaire;

  IF v_mv_total IS DISTINCT FROM v_source_total THEN
    RAISE EXCEPTION 'Test echoue : total de la vue materialisee (%) != source (%)',
      v_mv_total, v_source_total;
  END IF;
  RAISE NOTICE 'OK refresh et contenu mv_frais_par_port';
END;
$$;

BEGIN;

SET LOCAL ROLE agent_douane;
DO $$
BEGIN
  IF NOT has_table_privilege(current_user, 'public.inspection_douane', 'INSERT')
     OR has_table_privilege(current_user, 'public.conteneur', 'UPDATE') THEN
    RAISE EXCEPTION 'Test echoue : droits agent_douane incorrects';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM v_manifeste) THEN
    RAISE EXCEPTION 'Test echoue : agent_douane ne peut pas lire v_manifeste';
  END IF;

  BEGIN
    UPDATE conteneur SET statut = statut WHERE false;
    RAISE EXCEPTION 'Test echoue : agent_douane peut modifier conteneur';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'OK refus UPDATE pour agent_douane';
  END;
END;
$$;

SET LOCAL ROLE logisticien;
DO $$
BEGIN
  IF NOT has_function_privilege(
       current_user,
       'public.vehicule_capacite_disponible(integer,timestamp with time zone,timestamp with time zone)',
       'EXECUTE'
     ) THEN
    RAISE EXCEPTION 'Test echoue : recherche capacite vehicule non accessible au logisticien';
  END IF;

  IF vehicule_capacite_disponible(
       1, '2031-01-01 08:00+01', '2031-01-02 08:00+01'
     ) IS NULL THEN
    RAISE EXCEPTION 'Test echoue : logisticien ne peut pas chercher un vehicule adapte';
  END IF;

  IF NOT has_function_privilege(
       current_user,
       'public.vehicule_disponible(integer,timestamp with time zone,timestamp with time zone,integer)',
       'EXECUTE'
     ) THEN
    RAISE EXCEPTION 'Test echoue : disponibilite vehicule non accessible au logisticien';
  END IF;

  IF NOT vehicule_disponible(
       1, '2031-01-01 08:00+01', '2031-01-02 08:00+01'
     ) THEN
    RAISE EXCEPTION 'Test echoue : logisticien ne peut pas verifier la disponibilite vehicule';
  END IF;

  IF NOT has_function_privilege(
       current_user, 'public.mission_peut_charger_conteneur(integer,integer)', 'EXECUTE'
     ) THEN
    RAISE EXCEPTION 'Test echoue : controle de capacite non accessible au logisticien';
  END IF;

  PERFORM mission_peut_charger_conteneur(1, 1);

  IF NOT has_column_privilege(current_user, 'public.conteneur', 'statut', 'UPDATE')
     OR has_column_privilege(current_user, 'public.conteneur', 'code_iso', 'UPDATE') THEN
    RAISE EXCEPTION 'Test echoue : droits de colonnes logisticien incorrects';
  END IF;

  BEGIN
    UPDATE conteneur SET code_iso = code_iso WHERE false;
    RAISE EXCEPTION 'Test echoue : logisticien peut modifier code_iso';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'OK refus UPDATE code_iso pour logisticien';
  END;
END;
$$;

SET LOCAL ROLE admin_port;
DO $$
BEGIN
  IF NOT has_table_privilege(current_user, 'public.mission', 'INSERT')
     OR NOT has_schema_privilege(current_user, 'public', 'CREATE') THEN
    RAISE EXCEPTION 'Test echoue : droits admin_port incorrects';
  END IF;
  RAISE NOTICE 'OK privileges admin_port';
END;
$$;

SET LOCAL ROLE armateur_atlas;
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM conteneur) OR EXISTS (
    SELECT 1 FROM conteneur
    WHERE id_proprietaire <> (
      SELECT id_proprietaire FROM proprietaire WHERE role_bd = current_user
    )
  ) THEN
    RAISE EXCEPTION 'Test echoue : RLS armateur_atlas incorrecte';
  END IF;
  IF has_table_privilege(current_user, 'public.mission', 'SELECT') THEN
    RAISE EXCEPTION 'Test echoue : armateur_atlas peut lire mission';
  END IF;
  RAISE NOTICE 'OK RLS et restriction armateur_atlas';
END;
$$;

SET LOCAL ROLE armateur_tassili;
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM conteneur) OR EXISTS (
    SELECT 1 FROM conteneur
    WHERE id_proprietaire <> (
      SELECT id_proprietaire FROM proprietaire WHERE role_bd = current_user
    )
  ) THEN
    RAISE EXCEPTION 'Test echoue : RLS armateur_tassili incorrecte';
  END IF;
  RAISE NOTICE 'OK RLS armateur_tassili';
END;
$$;

ROLLBACK;

\echo 'Tous les tests locaux, vues et permissions sont termines.'
