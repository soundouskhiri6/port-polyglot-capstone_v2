-- Donnees de reference + petites donnees generees (suffisant pour A et B).
-- Noms de ports reels, coordonnees approximatives ; tout le reste est fictif.
SELECT setseed(0.42);

INSERT INTO port (nom, ville, capacite_max_navires, latitude, longitude, services_disponibles) VALUES
 ('Port de Djen Djen','Jijel',20,36.82,5.89,'{conteneurs,vrac}'),
 ('Port de Skikda','Skikda',25,36.88,6.91,'{conteneurs,reefer,hydrocarbures}'),
 ('Port d''Alger','Alger',40,36.77,3.07,'{conteneurs,reefer,douane}'),
 ('Port d''Oran','Oran',30,35.71,-0.64,'{conteneurs,reefer}'),
 ('Port de Béjaïa','Béjaïa',22,36.75,5.09,'{conteneurs,hydrocarbures}'),
 ('Port d''Annaba','Annaba',18,36.90,7.77,'{conteneurs,vrac}'),
 ('Port de Mostaganem','Mostaganem',10,35.93,0.08,'{vrac}'),
 ('Port de Ghazaouet','Ghazaouet',8,35.10,-1.86,'{vrac}'),
 ('Port de Marseille','Marseille',60,43.33,5.34,'{conteneurs,reefer,douane}'),
 ('Port de Valence','Valence',70,39.44,-0.32,'{conteneurs,reefer}'),
 ('Port de Gênes','Gênes',55,44.40,8.91,'{conteneurs,reefer}'),
 ('Port de Radès','Tunis',20,36.80,10.28,'{conteneurs}');

INSERT INTO quai (id_port, numero)
SELECT p.id_port, n FROM port p CROSS JOIN generate_series(1,4) n ORDER BY p.id_port, n;

INSERT INTO capitaine (nom, prenom, numero_licence, annees_experience)
SELECT 'Nom'||i, 'Prenom'||i, 'LIC-'||lpad(i::text,5,'0'), (random()*30)::int
FROM generate_series(1,50) i;

INSERT INTO proprietaire (nom_compagnie, pays, code_compagnie, role_bd) VALUES
 ('Atlas Reefer (fictive)','Algérie','ATL','armateur_atlas'),
 ('Tassili Lines (fictive)','Algérie','TAS','armateur_tassili');
INSERT INTO proprietaire (nom_compagnie, pays, code_compagnie)
SELECT 'Compagnie fictive '||i, (ARRAY['Algérie','France','Espagne','Italie','Tunisie'])[1+i%5],
       'C'||lpad(i::text,3,'0')
FROM generate_series(3,20) i;

INSERT INTO porte_conteneurs (nom, immatriculation, capacite_tonnes, annee_construction, pavillon, nombre_slots_teu)
SELECT 'PC '||i, 'PC-'||lpad(i::text,4,'0'), 20000+i*100, 1995+i%28, 'DZ', 500+i*20
FROM generate_series(1,40) i;
INSERT INTO cargo_classique (nom, immatriculation, capacite_tonnes, annee_construction, pavillon, nombre_cales)
SELECT 'Cargo '||i, 'CG-'||lpad(i::text,4,'0'), 8000+i*100, 1990+i, 'DZ', 2+i%4
FROM generate_series(1,10) i;
INSERT INTO petrolier (nom, immatriculation, capacite_tonnes, annee_construction, pavillon, double_coque)
SELECT 'Petrolier '||i, 'PT-'||lpad(i::text,4,'0'), 50000+i*500, 2000+i, 'DZ', true
FROM generate_series(1,10) i;

-- Conteneur 1 = cas metier : viande congelee a -18 C
INSERT INTO conteneur (code_iso, id_proprietaire, is_frigorifique, temp_cible, dimensions,
                       poids_max_kg, poids_actuel_kg)
VALUES ('MARU0000001', 1, true, -18, ROW(6.06,2.44,2.59), 30480, 21000);

INSERT INTO conteneur (code_iso, id_proprietaire, is_frigorifique, temp_cible, dimensions,
                       matieres_dangereuses, poids_max_kg, poids_actuel_kg)
SELECT 'DZCU'||lpad(i::text,7,'0'),
       1 + i % 20,
       i % 5 = 0,
       CASE WHEN i % 5 = 0 THEN (ARRAY[-18,-5,4])[1 + i % 3] END,
       CASE WHEN i % 2 = 0 THEN ROW(6.06,2.44,2.59)::dimensions_t
                           ELSE ROW(12.19,2.44,2.59)::dimensions_t END,
       CASE WHEN i % 11 = 0
            THEN ARRAY[(ARRAY['inflammable','corrosif','toxique','gaz'])[1 + i % 4]]
            ELSE '{}'::text[] END,
       30480, 2000 + (random()*25000)::int
FROM generate_series(2,2000) i;

-- Missions 1 et 2 : Marseille -> Skikda -> Alger
INSERT INTO mission (id_vehicule, id_capitaine, id_port_depart, id_port_arrivee,
                     date_depart, date_arrivee_prevue, date_arrivee_reelle, statut) VALUES
 (1, 1, 9, 2, '2026-01-02 08:00+01','2026-01-03 18:00+01','2026-01-03 19:00+01','terminee'),
 (2, 2, 2, 3, '2026-01-06 08:00+01','2026-01-07 06:00+01','2026-01-07 07:00+01','terminee');

-- 998 autres missions (navires 1 a 50 : porte-conteneurs et cargos)
INSERT INTO mission (id_vehicule, id_capitaine, id_port_depart, id_port_arrivee,
                     date_depart, date_arrivee_prevue, date_arrivee_reelle, statut)
SELECT 1 + i % 50, 1 + i % 50, d, 1 + (d - 1 + ecart) % 12,
       t, t + interval '36 hours', t + interval '38 hours', 'terminee'
FROM (SELECT i,
             1 + floor(random()*12)::int AS d,
             1 + floor(random()*11)::int AS ecart,       -- 1..11 : arrivee <> depart
             timestamptz '2026-01-01 00:00+01' + i * interval '7 hours' AS t
      FROM generate_series(3,1000) i) s
ORDER BY i;

-- Itineraires coherents : chaque depart se fait du port ou le conteneur est arrive
INSERT INTO conteneur_mission
SELECT 1, id_mission, 'B01-R01-T01', date_depart - interval '2 hours',
       date_arrivee_reelle + interval '2 hours', 21000
FROM mission WHERE id_mission IN (1,2);

DO $$
DECLARE
  c record; m record;
  v_port int; v_apres timestamptz;
BEGIN
  FOR c IN SELECT id_conteneur, poids_actuel_kg FROM conteneur
           WHERE id_conteneur > 1 ORDER BY id_conteneur LOOP
    IF c.id_conteneur <= 30 THEN           -- 29 conteneurs voyagent d'abord avec le n. 1
      v_port := 9; v_apres := '2026-01-01';
    ELSE
      v_port := 1 + floor(random()*12)::int;
      v_apres := timestamptz '2026-01-01' + random() * interval '180 days';
    END IF;
    FOR leg IN 1..4 LOOP
      SELECT * INTO m FROM mission
      WHERE id_port_depart = v_port AND date_depart > v_apres
      ORDER BY date_depart, id_mission
      LIMIT 1
      OFFSET CASE WHEN c.id_conteneur <= 30 AND leg = 1 THEN 0
                  ELSE floor(random()*3)::int END;
      EXIT WHEN NOT FOUND;
      INSERT INTO conteneur_mission VALUES
        (c.id_conteneur, m.id_mission,
         format('B%s-R%s-T%s', 1+c.id_conteneur%20, 1+leg, 1+c.id_conteneur%6),
         m.date_depart - interval '2 hours',
         m.date_arrivee_reelle + interval '2 hours',
         NULLIF(c.poids_actuel_kg, 0));
      v_port := m.id_port_arrivee;
      v_apres := m.date_arrivee_reelle + interval '6 hours';
    END LOOP;
  END LOOP;
END $$;

-- Reservations : premier quai libre du port d'arrivee
DO $$
DECLARE m record; v_quai int; v_debut timestamptz; v_fin timestamptz;
BEGIN
  FOR m IN SELECT * FROM mission ORDER BY id_mission LOOP
    v_debut := m.date_arrivee_prevue;
    v_fin   := v_debut + interval '12 hours';
    SELECT id_quai INTO v_quai FROM quai
    WHERE id_port = m.id_port_arrivee AND quai_disponible(id_quai, v_debut, v_fin)
    ORDER BY numero LIMIT 1;
    IF FOUND THEN
      CALL reserver_quai(v_quai, m.id_mission, v_debut, v_fin);
    END IF;
  END LOOP;
END $$;

INSERT INTO frais_portuaire (id_reservation, type_frais, montant_dzd, date_emission)
SELECT r.id_reservation, t.type_frais, (10000 + random()*90000)::numeric(12,2), r.date_fin::date
FROM reservation_quai r
CROSS JOIN (VALUES ('amarrage'),('manutention')) t(type_frais);

INSERT INTO inspection_douane (id_conteneur, id_port, date_inspection, agent, resultat, rapport)
SELECT cm.id_conteneur, m.id_port_arrivee, cm.date_dechargement, 'agent_douane',
       CASE WHEN cm.id_conteneur % 17 = 0 THEN 'non_conforme' ELSE 'conforme' END,
       'Rapport fictif'
FROM conteneur_mission cm JOIN mission m USING (id_mission)
WHERE (cm.id_conteneur + cm.id_mission) % 23 = 0;

REFRESH MATERIALIZED VIEW mv_frais_par_port;
ANALYZE;

-- Statuts realistes : 5 missions futures planifiees (sans conteneurs ni reservation)
INSERT INTO mission (id_vehicule, id_capitaine, id_port_depart, id_port_arrivee,
                     date_depart, date_arrivee_prevue, statut)
SELECT i, i, 9, 1 + i, timestamptz '2027-02-01 08:00+01' + i * interval '1 day',
       timestamptz '2027-02-02 18:00+01' + i * interval '1 day', 'planifiee'
FROM generate_series(1,5) i;
-- Les conteneurs non conformes sont bloques en inspection
UPDATE conteneur SET statut = 'en_inspection'
WHERE id_conteneur IN (SELECT id_conteneur FROM inspection_douane WHERE resultat = 'non_conforme');
ANALYZE;