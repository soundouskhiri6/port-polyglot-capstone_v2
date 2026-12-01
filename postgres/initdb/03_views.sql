-- Vue : contenu de chaque mission. security_invoker : la RLS de l'appelant s'applique.
CREATE VIEW v_manifeste WITH (security_invoker = true) AS
SELECT cm.id_mission, c.code_iso, cm.position_bord, c.matieres_dangereuses
FROM conteneur_mission cm
JOIN conteneur c USING (id_conteneur);

-- Vue materialisee : frais par port et par mois (REFRESH apres chargement)
CREATE MATERIALIZED VIEW mv_frais_par_port AS
SELECT p.id_port, p.nom,
       date_trunc('month', f.date_emission)::date AS mois,
       sum(f.montant_dzd) AS total_dzd
FROM frais_portuaire f
JOIN reservation_quai r USING (id_reservation)
JOIN quai q USING (id_quai)
JOIN port p USING (id_port)
GROUP BY p.id_port, p.nom, mois;
