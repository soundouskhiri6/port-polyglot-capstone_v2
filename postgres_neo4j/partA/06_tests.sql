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
